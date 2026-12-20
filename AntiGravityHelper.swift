import Foundation
import RealityKit
import simd

/// 反重力物理、桌面倾斜 PID 稳态与悬浮弹道配置参数
struct AntiGravityConfig {
    /// 是否开启反重力补偿系统
    var isEnabled: Bool = true

    /// 姿态 PID 比例增益（按转动惯量归一化，对应自然回复角频率的平方，值越大越快扶正）
    var uprightKp: Float = 30.0

    /// 姿态 PID 积分增益（消除倾斜桌面或偏心受击带来的稳态倾角残差）
    var uprightKi: Float = 6.0

    /// 姿态 PID 微分阻尼增益（抑制扶正过程中的来回摆动）
    var uprightKd: Float = 5.5

    /// 建筑反重力补偿比例（0 = 标准地球重力 9.81 m/s²，1 = 完全悬浮）
    var structureGravityCompensation: Float = 0.68

    /// 反重力微悬浮净空高度（米，建筑在倾斜桌面上保持竖直浮空的基准高度）
    var hoverAltitude: Float = 0.012

    /// 悬浮高度 PD 控制参数（防止高补偿比例下建筑失控飞向天花板）
    var hoverKp: Float = 28.0
    var hoverKd: Float = 7.5

    /// 水平防滑阻尼（抵消倾斜桌面的下滑分力并抑制飘移）
    var lateralDamping: Float = 3.2

    /// 炮弹抛物线升力补偿（0 = 标准抛物线，0.85 = 科幻低重力长弧弹道）
    var ballisticLiftRatio: Float = 0.55

    /// 碎屑漂浮的基础浮力系数
    var debrisBuoyancyRatio: Float = 0.78

    /// 碎屑向下飘落时的空气阻尼系数（越大下落越缓慢轻盈）
    var debrisSlowFallDamping: Float = 6.5

    /// PID 积分限幅（抗积分饱和，避免受重击后出现甩尾过冲）
    var maxIntegralTilt: Float = 0.45

    /// 最大角加速度限幅（rad/s²，结合实体转动惯量防止数值不稳定）
    var maxAngularAcceleration: Float = 95.0

    /// 最大线性补偿加速度限幅（m/s²）
    var maxLinearAcceleration: Float = 22.0

    /// 最大允许倾斜角（超过此角度后视为建筑已被击倒，解除扶正使其自然坍塌）
    var toppleAngleThresholdRadians: Float = 0.92 // 约 53°

    /// 虚拟桌面倾角测试（度）：即使在完全水平的桌面上也可模拟倾斜重力扰动，直观验证 PID 效果
    var simulatedTiltDegrees: Float = 0.0
}

/// 单个建筑实体的 PID 稳态记忆状态
private struct UprightPIDState {
    var integralTilt: SIMD3<Float> = .zero
    var integralHeight: Float = 0.0
    var hoverPhase: Float
}

/// 反重力补偿、倾斜桌面 PID 稳态与悬浮弹道物理引擎
/// 核心能力：
/// 1. 桌面轻微倾斜时通过「惯量归一化 PID 扶正力矩 + 垂直悬浮高度控制器 + 切向防滑补偿」维持建筑竖直稳定；
/// 2. 发射炮弹时根据当前升力系数解析计算低重力/悬浮弧线弹道并输出实时预览点；
/// 3. 建筑碎裂坍塌后对楼体碎块施加高浮力 + 垂直缓落阻尼，营造慢动作漂浮散落效果。
final class AntiGravityHelper {
    /// RealityKit 默认世界重力加速度（m/s²）
    static let standardGravity: Float = 9.81

    var config: AntiGravityConfig
    private var pidStates: [ObjectIdentifier: UprightPIDState] = [:]

    init(config: AntiGravityConfig = AntiGravityConfig()) {
        self.config = config
    }

    /// 清理已销毁建筑的 PID 积分状态
    func removeState(for entity: Entity) {
        pidStates.removeValue(forKey: ObjectIdentifier(entity))
    }

    /// 清空全部 PID 状态（重置战场时调用）
    func resetAllStates() {
        pidStates.removeAll()
    }

    // MARK: - 1. 建筑竖直悬浮与倾斜桌面 PID 稳定

    /// 对防御建筑施加反重力悬浮、倾斜桌面防滑以及惯量归一化 PID 竖直稳态控制
    /// - Parameters:
    ///   - entity: 动态刚体建筑实体
    ///   - restWorldPosition: 建筑在桌面锚点上的参考静止世界位置（含半高）
    ///   - tableSurfaceNormal: 真实扫描得到的桌面法向量（世界空间）
    ///   - integrityRatio: 建筑剩余耐久比例（0~1，重伤建筑稳态减弱，呈现明显摇晃）
    ///   - elapsedTime: 累计运行时间（秒，用于悬浮微幅呼吸起伏）
    ///   - deltaTime: 当前帧步长（秒）
    func applyUprightStabilization(
        to entity: ModelEntity,
        restWorldPosition: SIMD3<Float>,
        tableSurfaceNormal: SIMD3<Float>,
        integrityRatio: Float,
        elapsedTime: Float,
        deltaTime: Float
    ) {
        guard let body = entity.physicsBody, body.mode == .dynamic else {
            return
        }

        let dt = min(max(deltaTime, 1.0 / 120.0), 1.0 / 20.0)
        let mass = max(0.05, body.massProperties.mass)
        let worldUp = SIMD3<Float>(0, 1, 0)

        // 若用户开启了「虚拟倾斜测试」，施加等效侧向坡面重力扰动（即使反重力关闭也生效，方便对比开关差异）
        let simulatedDisturbance = computeSimulatedSlopeForce(mass: mass)
        if simd_length_squared(simulatedDisturbance) > 1e-6 {
            entity.addForce(simulatedDisturbance, relativeTo: nil)
            // 当反重力关闭时，给建筑顶部施加轻微倾覆力矩以体现坡面倾倒趋势
            if !config.isEnabled {
                let inertia = effectiveHorizontalInertia(from: body)
                let tipTorque = SIMD3<Float>(0, 0, -sin(config.simulatedTiltDegrees * .pi / 180.0)) * (inertia * 14.0)
                entity.addTorque(tipTorque, relativeTo: nil)
            }
        }

        guard config.isEnabled else {
            pidStates.removeValue(forKey: ObjectIdentifier(entity))
            return
        }

        let key = ObjectIdentifier(entity)
        var state = pidStates[key] ?? UprightPIDState(hoverPhase: Float.random(in: 0...(2 * .pi)))

        let comp = max(0.0, min(1.0, config.structureGravityCompensation))
        let integrityScale = 0.45 + 0.55 * max(0.0, min(1.0, integrityRatio))

        // 计算建筑当前局部 +Y 轴与世界竖直方向 (0, 1, 0) 的夹角
        let orientation = entity.orientation(relativeTo: nil)
        let currentUp = simd_normalize(orientation.act(worldUp))
        let dotValue = max(-1.0, min(1.0, simd_dot(currentUp, worldUp)))
        let tiltAngle = acos(dotValue)

        // 若建筑已被炮弹击歪超过倾覆阈值，解除强扶正，仅保留部分低重力缓倒浮力
        if tiltAngle >= config.toppleAngleThresholdRadians {
            let partialLift = worldUp * (mass * Self.standardGravity * comp * 0.45)
            entity.addForce(partialLift, relativeTo: nil)
            state.integralTilt = .zero
            state.integralHeight = 0
            pidStates[key] = state
            return
        }

        let linearVelocity = entity.physicsMotion?.linearVelocity ?? .zero
        let currentWorldPos = entity.position(relativeTo: nil)

        // --- A. 垂直上浮力与微悬浮高度 PID ---
        let activeHoverEnabled = (config.hoverAltitude > 0.001 && comp >= 0.42) || comp >= 0.85
        var verticalForceY: Float

        if activeHoverEnabled {
            // 激活悬浮稳定垫：使建筑平滑悬停在「桌面基准高度 + 悬浮净空 + 轻柔呼吸起伏」
            let bobAmplitude: Float = config.hoverAltitude > 0.001 ? (0.0022 * comp) : 0.0
            let bobOffset = sin(elapsedTime * 2.3 + state.hoverPhase) * bobAmplitude
            let targetWorldY = restWorldPosition.y + config.hoverAltitude * comp + bobOffset

            let heightError = targetWorldY - currentWorldPos.y
            state.integralHeight = max(-0.04, min(0.04, state.integralHeight + heightError * dt))

            let hoverAccel = config.hoverKp * heightError
                + 5.0 * state.integralHeight
                - config.hoverKd * linearVelocity.y
            let clampedHoverAccel = max(-config.maxLinearAcceleration, min(config.maxLinearAcceleration, hoverAccel))

            // 抵消地球重力并叠加悬浮高度闭环控制力
            verticalForceY = mass * (Self.standardGravity + clampedHoverAccel)
        } else {
            // 低补偿区间：建筑稳稳落在桌面上，仅按比例减轻等效重力并抑制竖直反弹
            let verticalDamp = -linearVelocity.y * 1.8 * comp
            verticalForceY = mass * (Self.standardGravity * comp + verticalDamp)
            state.integralHeight = 0
        }

        // --- B. 倾斜桌面切向防滑与水平防漂移补偿 ---
        let normal = simd_normalize(tableSurfaceNormal)
        let gravityVec = SIMD3<Float>(0, -Self.standardGravity, 0)
        // 真实倾斜桌面的沿坡面下滑重力分量：g_parallel = g - (g · n) n
        let downhillGravity = gravityVec - simd_dot(gravityVec, normal) * normal
        let antiSlipForce = (-downhillGravity * mass - simulatedDisturbance) * comp

        // 水平阻尼：允许炮弹击退，同时防止建筑在悬浮状态下无休止滑出桌面
        let horizontalVel = SIMD3<Float>(linearVelocity.x, 0, linearVelocity.z)
        let lateralDampForce = -horizontalVel * (config.lateralDamping * mass * comp)

        var totalForce = SIMD3<Float>(0, verticalForceY, 0) + antiSlipForce + lateralDampForce
        let maxForce = mass * (Self.standardGravity + config.maxLinearAcceleration)
        let forceMag = simd_length(totalForce)
        if forceMag > maxForce {
            totalForce = (totalForce / forceMag) * maxForce
        }
        entity.addForce(totalForce, relativeTo: nil)

        // --- C. 惯量归一化姿态 PID 扶正力矩 ---
        let axis = simd_cross(currentUp, worldUp)
        let axisLength = simd_length(axis)
        let errorVector: SIMD3<Float> = axisLength > 0.0002 ? (axis / axisLength) * tiltAngle : .zero

        // 积分项更新与抗饱和限幅
        state.integralTilt += errorVector * dt
        let integralMag = simd_length(state.integralTilt)
        if integralMag > config.maxIntegralTilt {
            state.integralTilt = (state.integralTilt / integralMag) * config.maxIntegralTilt
        }

        let angularVelocity = entity.physicsMotion?.angularVelocity ?? .zero
        // 仅阻尼俯仰/滚转角速度，同时轻微抑制无谓自旋
        let dampedAngVel = SIMD3<Float>(angularVelocity.x, angularVelocity.y * 0.45, angularVelocity.z)

        let rawAngularAccel = errorVector * config.uprightKp
            + state.integralTilt * config.uprightKi
            - dampedAngVel * config.uprightKd

        var scaledAngularAccel = rawAngularAccel * integrityScale
        let accelMag = simd_length(scaledAngularAccel)
        if accelMag > config.maxAngularAcceleration {
            scaledAngularAccel = (scaledAngularAccel / accelMag) * config.maxAngularAcceleration
        }

        // 乘以实体真实转动惯量，确保微缩桌面建筑（约 0.0005~0.002 kg·m²）绝不高频抖动
        let inertia = effectiveHorizontalInertia(from: body)
        let torque = scaledAngularAccel * inertia
        entity.addTorque(torque, relativeTo: nil)

        pidStates[key] = state
    }

    // MARK: - 2. 炮弹低重力悬浮弧线弹道

    /// 为飞行中的炮弹施加持续反重力升力补偿，形成平缓飘逸的悬浮抛物线
    func applyBallisticLift(to projectile: ModelEntity) {
        guard config.isEnabled,
              let body = projectile.physicsBody,
              body.mode == .dynamic else {
            return
        }

        let liftRatio = max(0.0, min(0.92, config.ballisticLiftRatio))
        let mass = max(0.02, body.massProperties.mass)
        let lift = SIMD3<Float>(0, 1, 0) * (mass * Self.standardGravity * liftRatio)
        projectile.addForce(lift, relativeTo: nil)
    }

    /// 根据发射点与目标点距离自动推荐舒适的弹道飞行时间
    func recommendedFlightTime(from start: SIMD3<Float>, to target: SIMD3<Float>) -> Float {
        let horizontalDist = simd_length(SIMD2<Float>(target.x - start.x, target.z - start.z))
        let baseTime = 0.46 + horizontalDist * 0.58
        let floatBonus: Float = config.isEnabled ? (0.18 * config.ballisticLiftRatio) : 0.0
        return max(0.45, min(1.35, baseTime + floatBonus))
    }

    /// 计算当前反重力系数下的有效重力加速度
    var effectiveBallisticGravity: Float {
        guard config.isEnabled else { return Self.standardGravity }
        let liftRatio = max(0.0, min(0.92, config.ballisticLiftRatio))
        return Self.standardGravity * (1.0 - liftRatio)
    }

    /// 解析求解从起点命中目标点所需的炮弹初速度向量（世界坐标系）
    func solveBallisticVelocity(
        from start: SIMD3<Float>,
        to target: SIMD3<Float>,
        flightTime: Float? = nil
    ) -> SIMD3<Float> {
        let t = max(0.28, flightTime ?? recommendedFlightTime(from: start, to: target))
        let displacement = target - start
        let gEff = effectiveBallisticGravity

        let vx = displacement.x / t
        let vz = displacement.z / t
        let vy = (displacement.y + 0.5 * gEff * t * t) / t
        return SIMD3<Float>(vx, vy, vz)
    }

    /// 采样弹道抛物线上的 3D 轨迹点，用于进攻模式下的实时悬浮弧线预览
    func sampleBallisticTrajectory(
        from start: SIMD3<Float>,
        initialVelocity: SIMD3<Float>,
        totalTime: Float,
        sampleCount: Int = 10
    ) -> [SIMD3<Float>] {
        guard sampleCount >= 2 else { return [start] }
        let gEff = effectiveBallisticGravity
        var points: [SIMD3<Float>] = []
        points.reserveCapacity(sampleCount)

        for i in 1...sampleCount {
            let fraction = Float(i) / Float(sampleCount)
            let t = totalTime * fraction
            let pos = start
                + initialVelocity * t
                + SIMD3<Float>(0, -0.5 * gEff * t * t, 0)
            points.append(pos)
        }
        return points
    }

    // MARK: - 3. 建筑碎块漂浮缓落效果

    /// 为楼体坍塌后飞散的模块化楼板与碎屑施加反重力浮力与缓落阻尼
    func applyDebrisSlowFall(to debris: ModelEntity, deltaTime: Float) {
        guard config.isEnabled,
              let body = debris.physicsBody,
              body.mode == .dynamic else {
            return
        }

        let mass = max(0.005, body.massProperties.mass)
        let comp = max(0.0, min(1.0, config.structureGravityCompensation))
        let effectiveBuoyancy = max(config.debrisBuoyancyRatio * min(1.0, comp + 0.25), comp * 0.92)

        // 基础向上浮力：让碎块呈现低重力失重飘散感
        let baseLift = SIMD3<Float>(0, 1, 0) * (mass * Self.standardGravity * min(0.95, effectiveBuoyancy))
        debris.addForce(baseLift, relativeTo: nil)

        if let motion = debris.physicsMotion {
            let vel = motion.linearVelocity
            // 仅在向下坠落时施加较强的空气缓落阻尼
            if vel.y < 0 {
                let dragY = -vel.y * config.debrisSlowFallDamping * mass
                debris.addForce(SIMD3<Float>(0, min(dragY, mass * 16.0), 0), relativeTo: nil)
            }
            // 轻微水平空气阻力，使爆裂碎块向四周展开后逐渐悬停缓落
            let horizontalDrag = SIMD3<Float>(-vel.x, 0, -vel.z) * (1.25 * mass)
            debris.addForce(horizontalDrag, relativeTo: nil)

            // 缓慢衰减旋转角速度，营造电影感失重慢旋
            let angVel = motion.angularVelocity
            if simd_length_squared(angVel) > 0.01 {
                let inertia = effectiveHorizontalInertia(from: body)
                debris.addTorque(-angVel * (inertia * 2.2), relativeTo: nil)
            }
        }
        _ = deltaTime
    }

    // MARK: - 内部物理计算辅助

    private func computeSimulatedSlopeForce(mass: Float) -> SIMD3<Float> {
        guard config.simulatedTiltDegrees > 0.1 else { return .zero }
        let rad = config.simulatedTiltDegrees * (.pi / 180.0)
        return SIMD3<Float>(sin(rad), 0, 0) * (mass * Self.standardGravity)
    }

    private func effectiveHorizontalInertia(from body: PhysicsBodyComponent) -> Float {
        let inertiaVec = body.massProperties.inertia
        let avg = (inertiaVec.x + inertiaVec.z) * 0.5
        if avg.isFinite && avg > 0.00008 {
            return avg
        }
        // 回退估算值（典型微缩桌面建筑转动惯量量级）
        return max(0.00025, body.massProperties.mass * 0.0016)
    }
}
