import Foundation
import RealityKit
import UIKit
import Combine

/// 现代战争进攻方装甲/机甲/无人机运行时记录
final class TroopRecord {
    let id: UUID = UUID()
    let kind: AttackerUnitKind
    let entity: ModelEntity
    let bodyPivot: Entity
    let turretPivot: Entity?
    let legL: Entity?
    let legR: Entity?
    let rotors: [Entity]
    let muzzleFlash: Entity?
    let healthBarPivot: Entity
    let healthBarFill: ModelEntity
    let healthBarWidth: Float

    var maxHealth: Float
    var health: Float
    var isDead: Bool = false
    var spawnTime: TimeInterval
    var walkPhase: Float = Float.random(in: 0...(2 * .pi))
    var attackCooldown: Float = 0.35
    var shotIndex: Int = 0
    private var muzzleFlashTimer: Float = 0

    init(kind: AttackerUnitKind, rig: BuildingFactory.UnitVisualRig, spawnTime: TimeInterval) {
        self.kind = kind
        self.entity = rig.root
        self.bodyPivot = rig.bodyPivot
        self.turretPivot = rig.turretPivot
        self.legL = rig.legL
        self.legR = rig.legR
        self.rotors = rig.rotors
        self.muzzleFlash = rig.muzzleFlash
        self.healthBarPivot = rig.healthBarPivot
        self.healthBarFill = rig.healthBarFill
        self.healthBarWidth = rig.healthBarWidth
        self.maxHealth = kind.maxHealth
        self.health = kind.maxHealth
        self.spawnTime = spawnTime
    }

    func triggerMuzzleFlash(duration: Float = 0.08) {
        muzzleFlashTimer = duration
        muzzleFlash?.isEnabled = true
    }

    func takeDamage(_ amount: Float) -> Bool {
        guard !isDead else { return false }
        health = max(0, health - amount)

        let ratio = max(0.001, health / maxHealth)
        healthBarFill.scale.x = ratio
        healthBarFill.position.x = healthBarWidth * 0.5 * (1.0 - ratio)
        let color: UIColor = ratio > 0.5 ? .systemOrange : .systemRed
        healthBarFill.model?.materials = [UnlitMaterial(color: color)]

        if health <= 0 {
            isDead = true
            return true
        }
        return false
    }

    func updateVisuals(deltaTime: Float, cameraWorldPosition: SIMD3<Float>) {
        if muzzleFlashTimer > 0 {
            muzzleFlashTimer = max(0, muzzleFlashTimer - deltaTime)
            if muzzleFlashTimer == 0 {
                muzzleFlash?.isEnabled = false
            }
        }

        // 武装无人机 4 组旋翼高速自转
        if !rotors.isEmpty {
            let spin = simd_quatf(angle: deltaTime * 32.0, axis: SIMD3<Float>(0, 1, 0))
            for rotor in rotors {
                rotor.orientation *= spin
            }
        }

        let pivotWorld = healthBarPivot.position(relativeTo: nil)
        if simd_distance_squared(pivotWorld, cameraWorldPosition) > 0.0025 {
            healthBarPivot.look(
                at: cameraWorldPosition,
                from: pivotWorld,
                upVector: SIMD3<Float>(0, 1, 0),
                relativeTo: nil
            )
        }
    }
}

/// 抛射物类别：进攻方高爆抛物线炮弹 / 防守方电磁轨道拦截弹 / 机甲与坦克远程弹药
enum ProjectileKind {
    case cannonShell
    case turretBolt
    case unitShot(damage: Float, isHeavy: Bool)
}

/// 飞行抛射物记录
final class ProjectileRecord {
    let id: UUID = UUID()
    let entity: ModelEntity
    let kind: ProjectileKind
    let createdAt: TimeInterval
    let maxLifetime: TimeInterval
    var hasDetonated: Bool = false
    var trailAccumulator: Float = 0

    init(entity: ModelEntity, kind: ProjectileKind, createdAt: TimeInterval, maxLifetime: TimeInterval) {
        self.entity = entity
        self.kind = kind
        self.createdAt = createdAt
        self.maxLifetime = maxLifetime
    }
}

/// 碎屑与火花生命周期记录
struct TimedEntityRecord {
    let id: UUID = UUID()
    let entity: ModelEntity
    let createdAt: TimeInterval
    let maxLifetime: TimeInterval
    let isFloatingDebris: Bool
}

/// 爆炸冲击波球体动画记录
struct ShockwaveVFXRecord {
    let entity: ModelEntity
    let createdAt: TimeInterval
    let duration: TimeInterval
    let maxScale: Float
}

/// 翻腾火球与上升黑烟柱粒子记录
struct FireSmokePuffRecord {
    let entity: ModelEntity
    let createdAt: TimeInterval
    let duration: TimeInterval
    let velocity: SIMD3<Float>
    let startScale: Float
    let endScale: Float
    let isSmoke: Bool
}

/// 贴地水平扩散冲击波光环记录
struct GroundShockRingRecord {
    let entity: Entity
    let createdAt: TimeInterval
    let duration: TimeInterval
    let startScale: Float
    let maxScale: Float
}

/// 爆炸瞬态动态点光源记录（最多并发 2 盏，保证 60fps 移动端渲染预算）
struct BlastLightRecord {
    let entity: Entity
    let createdAt: TimeInterval
    let duration: TimeInterval
    let peakIntensity: Float
}

/// 桌面焦黑弹坑贴花记录
struct ScorchDecalRecord {
    let entity: ModelEntity
    let createdAt: TimeInterval
    let maxLifetime: TimeInterval
}

/// 炮口空气压力冲击环动画记录
struct MuzzleRingRecord {
    let entity: Entity
    let direction: SIMD3<Float>
    let createdAt: TimeInterval
    let duration: TimeInterval
    let maxScale: Float
}

/// 特斯拉高压分支闪电链动画记录
struct TeslaArcRecord {
    let segments: [ModelEntity]
    let createdAt: TimeInterval
    let duration: TimeInterval
}

/// 建筑全息青光牵引空降部署动画记录（复刻参考视频 00:12–00:17）
struct DropInAnimationRecord {
    let buildingKey: ObjectIdentifier
    let building: BuildingRecord
    let beamRoot: Entity
    let scanRing: Entity
    let startY: Float
    let targetY: Float
    let createdAt: TimeInterval
    let duration: TimeInterval
}

/// VTOL-07 螺旋制导白烟尾迹空地导弹记录（复刻参考视频 00:20–00:31）
final class GuidedMissileRecord {
    let id: UUID = UUID()
    let entity: ModelEntity
    let contrailNode: Entity
    let startLocal: SIMD3<Float>
    var targetLocal: SIMD3<Float>
    let targetBuildingKey: ObjectIdentifier?
    let createdAt: TimeInterval
    let flightDuration: TimeInterval
    let spiralRadius: Float
    let spiralTurns: Float
    let spiralPhase: Float
    let arcLift: Float
    let damage: Float
    var hasDetonated: Bool = false

    init(
        entity: ModelEntity,
        contrailNode: Entity,
        startLocal: SIMD3<Float>,
        targetLocal: SIMD3<Float>,
        targetBuildingKey: ObjectIdentifier?,
        createdAt: TimeInterval,
        flightDuration: TimeInterval,
        spiralRadius: Float,
        spiralTurns: Float,
        spiralPhase: Float,
        arcLift: Float,
        damage: Float
    ) {
        self.entity = entity
        self.contrailNode = contrailNode
        self.startLocal = startLocal
        self.targetLocal = targetLocal
        self.targetBuildingKey = targetBuildingKey
        self.createdAt = createdAt
        self.flightDuration = flightDuration
        self.spiralRadius = spiralRadius
        self.spiralTurns = spiralTurns
        self.spiralPhase = spiralPhase
        self.arcLift = arcLift
        self.damage = damage
    }
}

/// 独立 iOS 18 RealityKit GPU 粒子节点生命周期托管记录（火球/烟花火星/滞空黑烟/导弹滞空尾烟）
struct TimedGPUParticleRecord {
    let entity: Entity
    let createdAt: TimeInterval
    let maxLifetime: TimeInterval
}

/// DEF-01 双联重机炮错峰三连发曳光弹排程记录
struct DelayedTurretBurst {
    let buildingKey: ObjectIdentifier
    let targetUnitKey: ObjectIdentifier
    let fireAt: TimeInterval
    let barrelSide: Float
}

/// 现代战争攻防战斗、轨道防空炮塔 AI、三兵种协同推进、弹道模拟与胜负结算核心管理器
@MainActor
final class CombatManager {
    private weak var arView: ARView?
    private weak var gameState: GameState?
    private let antiGravityHelper: AntiGravityHelper

    var tableSurfaceNormalProvider: () -> SIMD3<Float> = { SIMD3<Float>(0, 1, 0) }
    var tableAnchorProvider: () -> AnchorEntity? = { nil }
    var screenCenterAimProvider: () -> SIMD3<Float>? = { nil }
    var onFrameTick: (() -> Void)?

    // 双人近场联机同步回调（由 ARViewContainer 绑定至 MultiplayerManager）
    var onLocalBuildingPlaced: ((BuildingKind, SIMD3<Float>, Bool) -> Void)?
    var onLocalUndoBuilding: (() -> Void)?
    var onLocalPresetFortress: (() -> Void)?
    var onLocalBattleStarted: ((Bool) -> Void)?
    var onLocalUnitsDeployed: ((AttackerUnitKind, [SIMD3<Float>]) -> Void)?
    var onLocalCannonFired: ((SIMD3<Float>, SIMD3<Float>) -> Void)?
    var onLocalRematch: ((Bool) -> Void)?
    var onLocalResetBattlefield: (() -> Void)?

    private var buildings: [ObjectIdentifier: BuildingRecord] = [:]
    private var placementOrder: [ObjectIdentifier] = []
    private var troops: [ObjectIdentifier: TroopRecord] = [:]
    private var projectiles: [ObjectIdentifier: ProjectileRecord] = [:]
    private var debrisList: [TimedEntityRecord] = []
    private var shockwaves: [ShockwaveVFXRecord] = []
    private var fireSmokePuffs: [FireSmokePuffRecord] = []
    private var groundShockRings: [GroundShockRingRecord] = []
    private var blastLights: [BlastLightRecord] = []
    private var scorchDecals: [ScorchDecalRecord] = []
    private var muzzleRings: [MuzzleRingRecord] = []
    private var teslaArcs: [TeslaArcRecord] = []
    private var dropInAnimations: [DropInAnimationRecord] = []
    private var guidedMissiles: [GuidedMissileRecord] = []
    private var gpuParticleHolders: [TimedGPUParticleRecord] = []
    private var delayedTurretBursts: [DelayedTurretBurst] = []

    /// 进攻模式实时弹道预览点
    private var trajectoryAnchor: AnchorEntity?
    private var trajectoryDots: [ModelEntity] = []
    private let trajectoryDotCount = 12

    /// 战前阵地蓝图快照
    private var savedBlueprint: [SavedBuildingSpec] = []
    private var initialBattleBuildingCount: Int = 0
    private var battleStartedWithCores: Bool = false

    private var destroyedCount: Int = 0
    private var eliminatedTroopCount: Int = 0
    private var shotsFiredInRound: Int = 0
    private var elapsedTime: TimeInterval = 0
    private var roundElapsedSeconds: Float = 0
    private var roundTimerAccumulator: Float = 0
    private var cancellables: Set<AnyCancellable> = []

    init(arView: ARView, gameState: GameState, antiGravityHelper: AntiGravityHelper) {
        self.arView = arView
        self.gameState = gameState
        self.antiGravityHelper = antiGravityHelper
        setupTrajectoryPreview(in: arView)
        bindSceneEvents()
    }

    func teardown() {
        cancellables.removeAll()
        if let arView = arView, let trajAnchor = trajectoryAnchor {
            arView.scene.removeAnchor(trajAnchor)
        }
        trajectoryDots.removeAll()
    }

    private func bindSceneEvents() {
        guard let arView = arView else { return }

        arView.scene.publisher(for: SceneEvents.Update.self)
            .sink { [weak self] event in
                MainActor.assumeIsolated {
                    self?.stepSimulation(deltaTime: Float(event.deltaTime))
                }
            }
            .store(in: &cancellables)

        arView.scene.publisher(for: CollisionEvents.Began.self)
            .sink { [weak self] event in
                MainActor.assumeIsolated {
                    self?.handleCollision(entityA: event.entityA, entityB: event.entityB)
                }
            }
            .store(in: &cancellables)
    }

    // MARK: - 防御建造管理

    @discardableResult
    func registerBuilding(
        _ record: BuildingRecord,
        parentAnchor: AnchorEntity,
        skipSpacingCheck: Bool = false,
        fromRemote: Bool = false
    ) -> Bool {
        if !fromRemote && !skipSpacingCheck, let gs = gameState {
            if !gs.canControlDefend {
                HapticManager.shared.warning()
                gs.statusMessage = "联机中你当前是「进攻方」，无法建造防线（可在联机大厅一键换边）"
                return false
            }
            if gs.isMultiplayerConnected && gs.matchPhase == .fighting && !gs.infiniteAmmoSandbox {
                guard gs.defenderEmergencyBuilds > 0 else {
                    HapticManager.shared.warning()
                    gs.statusMessage = "本局战时应急增援配额已用尽！"
                    return false
                }
                gs.defenderEmergencyBuilds -= 1
            }
        }

        if !skipSpacingCheck && !fromRemote {
            let candidateXZ = SIMD2<Float>(record.restLocalPosition.x, record.restLocalPosition.z)
            let tooClose = buildings.values.contains { existing in
                guard !existing.isDestroyed else { return false }
                let pos = existing.entity.position(relativeTo: parentAnchor)
                return simd_distance(SIMD2<Float>(pos.x, pos.z), candidateXZ) < 0.072
            }
            if tooClose {
                HapticManager.shared.warning()
                gameState?.statusMessage = "该点位距已有建筑过近，请稍微拉开间距再部署"
                return false
            }
        }

        parentAnchor.addChild(record.entity)
        let key = ObjectIdentifier(record.entity)
        buildings[key] = record
        placementOrder.append(key)
        if gameState?.matchPhase == .fighting {
            initialBattleBuildingCount += 1
            if record.kind == .core { battleStartedWithCores = true }
        }

        // 启动全息青光空降牵引光柱动画（建筑从空中 +0.24m 穿过全息扫描光环平稳降落锁定月面！）
        let dropHeight: Float = 0.24
        let beamH: Float = max(0.28, record.totalHeight + 0.16)
        let beamR: Float = max(0.056, max(record.footprintSize.x, record.footprintSize.z) * 0.58)
        let beamRig = BuildingFactory.makeHolographicDropBeam(height: beamH, radius: beamR)
        beamRig.root.position = SIMD3<Float>(record.restLocalPosition.x, 0.002, record.restLocalPosition.z)
        parentAnchor.addChild(beamRig.root)

        record.entity.physicsBody?.mode = .kinematic
        record.entity.position = SIMD3<Float>(
            record.restLocalPosition.x,
            record.restLocalPosition.y + dropHeight,
            record.restLocalPosition.z
        )
        dropInAnimations.append(DropInAnimationRecord(
            buildingKey: key,
            building: record,
            beamRoot: beamRig.root,
            scanRing: beamRig.scanRing,
            startY: record.restLocalPosition.y + dropHeight,
            targetY: record.restLocalPosition.y,
            createdAt: elapsedTime,
            duration: skipSpacingCheck ? 0.58 : 0.48
        ))

        spawnShockwave(
            atLocal: SIMD3<Float>(record.restLocalPosition.x, 0.008, record.restLocalPosition.z),
            parentAnchor: parentAnchor,
            color: UIColor.systemCyan.withAlphaComponent(0.55),
            maxScale: 4.5,
            duration: 0.30
        )

        if !skipSpacingCheck {
            HapticManager.shared.placeBuilding()
            SoundEffectsManager.shared.play(.placeBuilding, volume: 0.78)
            if fromRemote {
                gameState?.statusMessage = "同伴防守方部署了「\(record.kind.rawValue)」（当前防线 \(buildings.count) 座）"
            } else {
                let groundLocal = SIMD3<Float>(
                    record.restLocalPosition.x,
                    max(0, record.restLocalPosition.y - record.footprintSize.y * 0.5 - 0.003),
                    record.restLocalPosition.z
                )
                onLocalBuildingPlaced?(record.kind, groundLocal, gameState?.matchPhase == .fighting)
                gameState?.statusMessage = "已部署「\(record.kind.rawValue)」（当前阵地共 \(buildings.count) 座设施）"
            }
        }
        syncCountsToHUD()
        return true
    }

    func deployPresetFortress(on parentAnchor: AnchorEntity, fromRemote: Bool = false) {
        if !fromRemote, let gs = gameState, !gs.canControlDefend {
            HapticManager.shared.warning()
            gs.statusMessage = "联机中由防守方部署堡垒（点右上角「联机」可自由互换阵营）"
            return
        }
        clearAllEntitiesOnly()
        let layout = BuildingFactory.presetFortressLayout()
        for spec in layout {
            let record = BuildingFactory.createBuilding(kind: spec.kind, at: spec.localPosition)
            registerBuilding(record, parentAnchor: parentAnchor, skipSpacingCheck: true, fromRemote: true)
        }
        savedBlueprint = layout
        gameState?.matchPhase = .preparing
        gameState?.matchSummary = nil
        gameState?.statusMessage = fromRemote
            ? "同伴已部署未来重装堡垒（DEF-01 炮塔 + 03号城墙 + 特斯拉电弧塔 + 聚变核心）"
            : "已部署未来重装堡垒（DEF-01 炮塔 + 03号城墙 + 特斯拉电弧塔 + 聚变核心）"
        if !fromRemote { onLocalPresetFortress?() }
        syncCountsToHUD()
    }

    func undoLastBuilding(fromRemote: Bool = false) {
        if !fromRemote, let gs = gameState, !gs.canControlDefend {
            HapticManager.shared.warning()
            gs.statusMessage = "联机中仅防守方可撤销设施"
            return
        }
        while let lastKey = placementOrder.popLast() {
            if let record = buildings.removeValue(forKey: lastKey) {
                antiGravityHelper.removeState(for: record.entity)
                record.entity.removeFromParent()
                gameState?.statusMessage = fromRemote ? "同伴撤销了「\(record.kind.rawValue)」" : "已撤销「\(record.kind.rawValue)」"
                if !fromRemote { onLocalUndoBuilding?() }
                syncCountsToHUD()
                return
            }
        }
        gameState?.statusMessage = "当前没有可撤销的防御设施"
    }

    func relocateEntities(from oldAnchor: AnchorEntity, to newAnchor: AnchorEntity) {
        antiGravityHelper.resetAllStates()

        for record in buildings.values where record.entity.parent === oldAnchor {
            let localTransform = record.entity.transform
            record.entity.removeFromParent()
            record.entity.transform = localTransform
            record.entity.physicsMotion?.linearVelocity = .zero
            record.entity.physicsMotion?.angularVelocity = .zero
            newAnchor.addChild(record.entity)
        }

        for troop in troops.values where troop.entity.parent === oldAnchor {
            let localTransform = troop.entity.transform
            troop.entity.removeFromParent()
            troop.entity.transform = localTransform
            newAnchor.addChild(troop.entity)
        }

        for proj in projectiles.values { proj.entity.removeFromParent() }
        projectiles.removeAll()
        for debris in debrisList { debris.entity.removeFromParent() }
        debrisList.removeAll()
        clearTransientVFX()
        syncCountsToHUD()
    }

    // MARK: - 攻防对局流控

    func beginBattleIfReady(fromRemote: Bool = false) {
        guard let gameState = gameState else { return }
        let intact = buildings.values.filter { !$0.isDestroyed }
        guard !intact.isEmpty else {
            gameState.statusMessage = "请先部署至少一座防御建筑再开战"
            return
        }
        if gameState.matchPhase == .fighting && !fromRemote { return }

        savedBlueprint = intact.map { record in
            let groundY = max(0, record.restLocalPosition.y - record.footprintSize.y * 0.5 - 0.003)
            return SavedBuildingSpec(
                kind: record.kind,
                localPosition: SIMD3<Float>(record.restLocalPosition.x, groundY, record.restLocalPosition.z)
            )
        }

        initialBattleBuildingCount = intact.count
        battleStartedWithCores = intact.contains { $0.kind == .core }
        destroyedCount = 0
        eliminatedTroopCount = 0
        shotsFiredInRound = 0
        roundElapsedSeconds = 0
        roundTimerAccumulator = 0

        gameState.resetRoundSupplies()
        gameState.matchPhase = .fighting
        if !fromRemote {
            onLocalBattleStarted?(gameState.infiniteAmmoSandbox)
        }
        syncCountsToHUD()
    }

    func rematchCurrentFortress(on parentAnchor: AnchorEntity, swapRoles: Bool = false, fromRemote: Bool = false) {
        let blueprint = savedBlueprint.isEmpty ? BuildingFactory.presetFortressLayout() : savedBlueprint
        clearAllEntitiesOnly()
        for spec in blueprint {
            let record = BuildingFactory.createBuilding(kind: spec.kind, at: spec.localPosition)
            registerBuilding(record, parentAnchor: parentAnchor, skipSpacingCheck: true, fromRemote: true)
        }
        savedBlueprint = blueprint
        gameState?.matchPhase = .preparing
        gameState?.showLiDARMeshOverlay = false
        if !fromRemote {
            onLocalRematch?(swapRoles)
        }
        if let gs = gameState, gs.isMultiplayerConnected {
            let nextRole = swapRoles ? gs.playerRole.opposite : gs.playerRole
            gs.mode = (nextRole == .defender) ? .defend : .attack
        } else {
            gameState?.mode = .attack
        }
        beginBattleIfReady(fromRemote: true)
        gameState?.statusMessage = swapRoles ? "攻防阵营已互换，新一轮桌面激战打响！" : "未来装甲防线已复原，新一轮攻防战打响！"
    }

    func resetAll(fromRemote: Bool = false) {
        clearAllEntitiesOnly()
        savedBlueprint.removeAll()
        initialBattleBuildingCount = 0
        battleStartedWithCores = false
        gameState?.matchPhase = .preparing
        gameState?.resetRoundSupplies()
        if !fromRemote { onLocalResetBattlefield?() }
        syncCountsToHUD()
    }

    private func clearAllEntitiesOnly() {
        for record in buildings.values { record.entity.removeFromParent() }
        buildings.removeAll()
        placementOrder.removeAll()
        for troop in troops.values { troop.entity.removeFromParent() }
        troops.removeAll()
        for proj in projectiles.values { proj.entity.removeFromParent() }
        projectiles.removeAll()
        for debris in debrisList { debris.entity.removeFromParent() }
        debrisList.removeAll()
        clearTransientVFX()
        antiGravityHelper.resetAllStates()
        destroyedCount = 0
        eliminatedTroopCount = 0
        shotsFiredInRound = 0
        roundElapsedSeconds = 0
        roundTimerAccumulator = 0
    }

    // MARK: - 进攻操作：投放现代机甲/坦克/无人机 + 发射高爆炮弹

    func deployUnits(kind: AttackerUnitKind, count: Int, on parentAnchor: AnchorEntity) {
        guard let gameState = gameState else { return }
        if !gameState.canControlAttack {
            HapticManager.shared.warning()
            gameState.statusMessage = "联机中你当前是「防守方」，无法派兵（可在联机大厅一键换边）"
            return
        }
        if gameState.matchPhase.isFinished {
            gameState.statusMessage = "本局已结算，请点击「原阵地再战」或「清空重建」"
            return
        }
        if gameState.matchPhase == .preparing && !buildings.isEmpty {
            beginBattleIfReady()
        }

        let spawnAllowed: Int
        if gameState.infiniteAmmoSandbox {
            spawnAllowed = count
        } else {
            let unitCost = kind.reserveCost
            guard gameState.remainingTroopReserves >= unitCost else {
                HapticManager.shared.warning()
                gameState.statusMessage = "装甲预备兵力不足！可开启「无限」模式继续投放"
                return
            }
            spawnAllowed = min(count, gameState.remainingTroopReserves / unitCost)
            gameState.remainingTroopReserves -= spawnAllowed * unitCost
        }

        let baseAngle = Float.random(in: 0...(2 * .pi))
        // 在平整月岩作战高原外缘（r ≈ 0.54~0.60m）集结突进，充分享受大型月球沙盘纵深推进感
        let spawnRadius: Float = min(ARSessionManager.battlefieldRadius * 0.68, 0.58)
        var positions: [SIMD3<Float>] = []
        for index in 0..<spawnAllowed {
            let spreadAngle = baseAngle + (Float(index) - Float(spawnAllowed - 1) * 0.5) * 0.26
            let r = spawnRadius + Float.random(in: -0.025...0.025)
            positions.append(SIMD3<Float>(cos(spreadAngle) * r, 0, sin(spreadAngle) * r))
        }

        spawnUnitsAtLocalPositions(kind: kind, positions: positions, on: parentAnchor, fromRemote: false)
        onLocalUnitsDeployed?(kind, positions)
    }

    func deployUnitsFromRemote(kind: AttackerUnitKind, positions: [SIMD3<Float>], on parentAnchor: AnchorEntity) {
        guard let gameState = gameState, !positions.isEmpty else { return }
        if gameState.matchPhase == .preparing && !buildings.isEmpty {
            beginBattleIfReady(fromRemote: true)
        }
        if !gameState.infiniteAmmoSandbox {
            gameState.remainingTroopReserves = max(0, gameState.remainingTroopReserves - positions.count * kind.reserveCost)
        }
        spawnUnitsAtLocalPositions(kind: kind, positions: positions, on: parentAnchor, fromRemote: true)
    }

    private func spawnUnitsAtLocalPositions(kind: AttackerUnitKind, positions: [SIMD3<Float>], on parentAnchor: AnchorEntity, fromRemote: Bool) {
        for spawnPos in positions {
            let rig = BuildingFactory.createUnitEntity(kind: kind, at: spawnPos)
            parentAnchor.addChild(rig.root)

            let record = TroopRecord(kind: kind, rig: rig, spawnTime: elapsedTime)
            troops[ObjectIdentifier(rig.root)] = record

            spawnShockwave(
                atLocal: SIMD3<Float>(spawnPos.x, kind.cruiseAltitude + 0.01, spawnPos.z),
                parentAnchor: parentAnchor,
                color: UIColor.systemOrange.withAlphaComponent(0.6),
                maxScale: 3.0,
                duration: 0.24
            )
        }
        gameState?.statusMessage = fromRemote
            ? "敌方进攻者投放了 \(positions.count) 台「\(kind.rawValue)」，防线告警！"
            : "已投放 \(positions.count) 台「\(kind.rawValue)」向防线突进！"
        syncCountsToHUD()
    }

    func fireCannon(on parentAnchor: AnchorEntity, explicitAimTargetWorld: SIMD3<Float>? = nil) {
        guard let arView = arView, let gameState = gameState else { return }
        if !gameState.canControlAttack {
            HapticManager.shared.warning()
            gameState.statusMessage = "联机中你当前是「防守方」，无法发射进攻炮弹（可在联机大厅一键换边）"
            return
        }

        if gameState.matchPhase.isFinished {
            gameState.statusMessage = "本局已结算，请点击「原阵地再战」或「清空重建」"
            return
        }
        if gameState.matchPhase == .preparing && !buildings.isEmpty {
            beginBattleIfReady()
        }

        if !gameState.infiniteAmmoSandbox {
            guard gameState.remainingShells > 0 else {
                HapticManager.shared.warning()
                gameState.statusMessage = "高爆炮弹已用尽！可开启「无限」模式体验"
                return
            }
            gameState.remainingShells -= 1
        }

        let startWorld = computeCannonMuzzleWorldPosition(from: arView)
        let targetWorld = resolveAimTargetWorld(
            explicitTarget: explicitAimTargetWorld,
            startWorld: startWorld,
            arView: arView,
            aimAssist: gameState.aimAssistEnabled
        )
        let flightTime = antiGravityHelper.recommendedFlightTime(from: startWorld, to: targetWorld)
        let launchVelocityWorld = antiGravityHelper.solveBallisticVelocity(
            from: startWorld,
            to: targetWorld,
            flightTime: flightTime
        )

        let localStart = parentAnchor.convert(position: startWorld, from: nil)
        let localEnd = parentAnchor.convert(position: startWorld + launchVelocityWorld, from: nil)
        let localVelocity = localEnd - localStart

        launchCannonShell(localStart: localStart, worldVelocity: launchVelocityWorld, on: parentAnchor)
        onLocalCannonFired?(localStart, localVelocity)
    }

    func fireCannonFromRemote(localStart: SIMD3<Float>, localVelocity: SIMD3<Float>, on parentAnchor: AnchorEntity) {
        guard let gameState = gameState else { return }
        if gameState.matchPhase == .preparing && !buildings.isEmpty {
            beginBattleIfReady(fromRemote: true)
        }
        if !gameState.infiniteAmmoSandbox {
            gameState.remainingShells = max(0, gameState.remainingShells - 1)
        }
        let worldStart = parentAnchor.convert(position: localStart, to: nil)
        let worldEnd = parentAnchor.convert(position: localStart + localVelocity, to: nil)
        let worldVelocity = worldEnd - worldStart
        launchCannonShell(localStart: localStart, worldVelocity: worldVelocity, on: parentAnchor)
    }

    private func launchCannonShell(localStart: SIMD3<Float>, worldVelocity: SIMD3<Float>, on parentAnchor: AnchorEntity) {
        let shellRadius: Float = 0.015
        let libs = TacticalMaterialLibrary.shared
        let shellMat = libs.emissiveMaterial(
            color: UIColor(red: 1.0, green: 0.45, blue: 0.12, alpha: 1.0),
            intensity: 3.0
        )
        let shell = ModelEntity(mesh: .generateSphere(radius: shellRadius), materials: [shellMat])
        let coreGlow = ModelEntity(
            mesh: .generateSphere(radius: shellRadius * 0.55),
            materials: [UnlitMaterial(color: UIColor(red: 1.0, green: 0.96, blue: 0.78, alpha: 1.0))]
        )
        shell.addChild(coreGlow)
        shell.name = "CannonShell_\(UUID().uuidString.prefix(5))"
        shell.position = localStart

        let shape = ShapeResource.generateSphere(radius: shellRadius)
        shell.components.set(CollisionComponent(
            shapes: [shape],
            filter: CollisionFilter(
                group: GameCollisionGroup.projectile,
                mask: [GameCollisionGroup.building, GameCollisionGroup.troop, GameCollisionGroup.desk, .sceneUnderstanding]
            )
        ))
        shell.components.set(PhysicsBodyComponent(
            shapes: [shape],
            mass: 0.22,
            material: .generate(staticFriction: 0.4, dynamicFriction: 0.3, restitution: 0.35),
            mode: .dynamic
        ))
        shell.components.set(PhysicsMotionComponent())
        parentAnchor.addChild(shell)
        shell.physicsMotion?.linearVelocity = worldVelocity

        let record = ProjectileRecord(entity: shell, kind: .cannonShell, createdAt: elapsedTime, maxLifetime: 4.2)
        projectiles[ObjectIdentifier(shell)] = record

        shotsFiredInRound += 1
        gameState?.totalShotsFired = shotsFiredInRound
        HapticManager.shared.fireCannon()
        SoundEffectsManager.shared.play(.cannonLaunch, volume: 0.92)
        syncCountsToHUD()
    }

    // MARK: - 每帧模拟循环

    private func stepSimulation(deltaTime: Float) {
        let safeDelta = min(max(deltaTime, 1.0 / 120.0), 1.0 / 20.0)
        elapsedTime += TimeInterval(safeDelta)
        onFrameTick?()

        guard let arView = arView else { return }
        let cameraWorldPos = arView.cameraTransform.translation
        let tableNormal = tableSurfaceNormalProvider()
        let parentAnchor = tableAnchorProvider()

        let antiGravOn = gameState?.antiGravityEnabled ?? true
        let activeDropKeys = Set(dropInAnimations.map { $0.buildingKey })

        // 0. 推进建筑全息青光空降牵引光柱动画（落地后解锁物理刚体并发射青光触地波纹）
        if let anchor = parentAnchor {
            updateDropInAnimations(parentAnchor: anchor)
            updateGuidedMissiles(deltaTime: safeDelta, parentAnchor: anchor)
            updateDelayedTurretBursts(parentAnchor: anchor)
        }

        // 1. 反重力 PID 稳态 + 建筑科幻视觉动画 + 受损建筑持续 GPU 冒烟与电弧火花
        for (key, record) in buildings where !record.isDestroyed {
            let restWorld: SIMD3<Float>
            if let anchor = parentAnchor {
                restWorld = anchor.convert(position: record.restLocalPosition, to: nil)
            } else {
                restWorld = record.entity.position(relativeTo: nil)
            }

            if !activeDropKeys.contains(key) {
                antiGravityHelper.applyUprightStabilization(
                    to: record.entity,
                    restWorldPosition: restWorld,
                    tableSurfaceNormal: tableNormal,
                    integrityRatio: record.healthRatio,
                    elapsedTime: Float(elapsedTime),
                    deltaTime: safeDelta
                )
            }
            record.updateVisuals(
                deltaTime: safeDelta,
                elapsedTime: Float(elapsedTime),
                cameraWorldPosition: cameraWorldPos,
                antiGravityEnabled: antiGravOn
            )

            // 血量低于 50% 的受损建筑自动挂载 iOS 18 GPU 持续黑烟粒子 + 偶发电弧火花
            if record.healthRatio < 0.50 {
                if record.damagedSmokeEntity == nil {
                    let smokeNode = Entity()
                    smokeNode.name = "DamagedBuildingSmokeGPU"
                    smokeNode.position = SIMD3<Float>(0, max(0.035, record.totalHeight * 0.58 - record.footprintSize.y * 0.5), 0)
                    smokeNode.components.set(BuildingFactory.makeDamagedBuildingSmokeEmitter())
                    record.entity.addChild(smokeNode)
                    record.damagedSmokeEntity = smokeNode
                }
                if let anchor = parentAnchor {
                    record.smolderTimer -= safeDelta
                    if record.smolderTimer <= 0 {
                        record.smolderTimer = Float.random(in: 0.35...0.65)
                        let baseLocal = record.entity.position(relativeTo: anchor)
                        let ventPos = baseLocal + SIMD3<Float>(
                            Float.random(in: -0.022...0.022),
                            max(0.03, record.totalHeight * Float.random(in: 0.45...0.78)),
                            Float.random(in: -0.022...0.022)
                        )
                        if Float.random(in: 0...1) < 0.45 {
                            let sparks = BuildingFactory.spawnRicochetSparks(
                                at: ventPos,
                                normalDir: SIMD3<Float>(0, 1, 0),
                                color: .systemCyan,
                                parentAnchor: anchor,
                                count: 2
                            )
                            for s in sparks {
                                debrisList.append(TimedEntityRecord(entity: s, createdAt: elapsedTime, maxLifetime: 0.48, isFloatingDebris: false))
                            }
                        }
                    }
                }
            }
        }

        // 2. 抛射物物理补偿 + 高爆炮弹/重型穿甲弹飞行烟火尾迹
        for proj in projectiles.values where !proj.hasDetonated {
            switch proj.kind {
            case .cannonShell:
                antiGravityHelper.applyBallisticLift(to: proj.entity)
                if let anchor = parentAnchor {
                    proj.trailAccumulator += safeDelta
                    if proj.trailAccumulator >= 0.036 {
                        proj.trailAccumulator = 0
                        let pLocal = proj.entity.position(relativeTo: anchor)
                        spawnFireSmokePuff(
                            atLocal: pLocal,
                            velocity: SIMD3<Float>(Float.random(in: -0.015...0.015), 0.035, Float.random(in: -0.015...0.015)),
                            startScale: 0.48,
                            endScale: 1.35,
                            duration: 0.34,
                            isSmoke: false,
                            color: UIColor(red: 1.0, green: 0.58, blue: 0.16, alpha: 1),
                            parentAnchor: anchor
                        )
                    }
                }
            case .turretBolt:
                if let body = proj.entity.physicsBody, body.mode == .dynamic {
                    let lift = SIMD3<Float>(0, 1, 0) * (body.massProperties.mass * AntiGravityHelper.standardGravity)
                    proj.entity.addForce(lift, relativeTo: nil)
                }
            case .unitShot(_, let isHeavy):
                if let body = proj.entity.physicsBody, body.mode == .dynamic {
                    let lift = SIMD3<Float>(0, 1, 0) * (body.massProperties.mass * AntiGravityHelper.standardGravity)
                    proj.entity.addForce(lift, relativeTo: nil)
                }
                if isHeavy, let anchor = parentAnchor {
                    proj.trailAccumulator += safeDelta
                    if proj.trailAccumulator >= 0.045 {
                        proj.trailAccumulator = 0
                        let pLocal = proj.entity.position(relativeTo: anchor)
                        spawnFireSmokePuff(
                            atLocal: pLocal,
                            velocity: SIMD3<Float>(0, 0.025, 0),
                            startScale: 0.32,
                            endScale: 0.95,
                            duration: 0.25,
                            isSmoke: true,
                            color: UIColor(red: 0.22, green: 0.20, blue: 0.20, alpha: 1),
                            parentAnchor: anchor
                        )
                    }
                }
            }
        }

        // 3. 模块碎块漂浮缓落
        for debris in debrisList where debris.isFloatingDebris {
            antiGravityHelper.applyDebrisSlowFall(to: debris.entity, deltaTime: safeDelta)
        }

        // 4. 轨道防空炮塔 AI（全 3D 仰角追踪地面机甲/坦克与空中无人机）
        if let anchor = parentAnchor {
            updateDefenderTurrets(deltaTime: safeDelta, parentAnchor: anchor)
            updateAttackingUnits(deltaTime: safeDelta, cameraWorldPosition: cameraWorldPos, parentAnchor: anchor)
        }

        // 5. 电影级爆炸特效、冲击波、动态光源衰减、过期清理、实时弹道预览与胜负判定
        updateShockwaves()
        updateCinematicVFX(deltaTime: safeDelta)
        cleanupExpiredEntities()
        updateTrajectoryPreview(arView: arView)
        updateMatchClockAndEvaluateOutcome(deltaTime: safeDelta)
    }

    // MARK: - 防守武器 AI：DEF-TWR 01 双联重机炮（抛壳+冲击环）& 特斯拉高压电弧塔（立体分支闪电链）

    private func updateDefenderTurrets(deltaTime: Float, parentAnchor: AnchorEntity) {
        let turretRange: Float = 0.88
        let teslaRange: Float = 0.72
        let livingUnits = troops.values.filter { !$0.isDead }
        guard !livingUnits.isEmpty else { return }

        for record in buildings.values where !record.isDestroyed {
            // A. 特斯拉高压电弧塔：周期向范围内 1~2 台敌军劈出立体分支链式闪电
            if record.kind == .tower {
                record.turretFireCooldown = max(0, record.turretFireCooldown - deltaTime)
                guard record.turretFireCooldown <= 0 else { continue }
                let towerLocal = record.entity.position(relativeTo: parentAnchor)
                let sortedUnits = livingUnits
                    .map { ($0, simd_distance($0.entity.position(relativeTo: parentAnchor), towerLocal)) }
                    .filter { $0.1 <= teslaRange }
                    .sorted { $0.1 < $1.1 }
                guard let first = sortedUnits.first?.0 else { continue }

                record.turretFireCooldown = 1.48
                let topLocal = towerLocal + SIMD3<Float>(0, record.totalHeight - record.footprintSize.y * 0.5 - 0.012, 0)
                let target1Local = first.entity.position(relativeTo: parentAnchor) + SIMD3<Float>(0, 0.022, 0)
                triggerTeslaStrike(from: topLocal, to: target1Local, target: first, damage: 32, parentAnchor: parentAnchor)

                // 链式电弧跳转至邻近第二台敌军！
                if sortedUnits.count > 1 {
                    let second = sortedUnits[1].0
                    let target2Local = second.entity.position(relativeTo: parentAnchor) + SIMD3<Float>(0, 0.022, 0)
                    if simd_distance(target1Local, target2Local) < 0.34 {
                        triggerTeslaStrike(from: target1Local, to: target2Local, target: second, damage: 18, parentAnchor: parentAnchor)
                    }
                }
                continue
            }

            // B. DEF-TWR 01 双联重机炮防御塔
            guard record.kind == .turret, let head = record.turretHead else { continue }
            record.turretFireCooldown = max(0, record.turretFireCooldown - deltaTime)

            let turretLocalPos = record.entity.position(relativeTo: parentAnchor)
            guard let nearestUnit = livingUnits.min(by: {
                simd_distance_squared($0.entity.position(relativeTo: parentAnchor), turretLocalPos)
                    < simd_distance_squared($1.entity.position(relativeTo: parentAnchor), turretLocalPos)
            }) else { continue }

            let unitPosInAnchor = nearestUnit.entity.position(relativeTo: parentAnchor)
            guard simd_distance(unitPosInAnchor, turretLocalPos) <= turretRange else { continue }

            var targetInBuilding = record.entity.convert(position: unitPosInAnchor + SIMD3<Float>(0, 0.016, 0), from: parentAnchor)
            if head.name == "CustomUSDZTurretPivot" {
                // 整座 .usdz 炮塔仅水平偏航追瞄，保持八角底座平稳贴合桌面不歪斜
                targetInBuilding.y = head.position.y
            }
            if simd_distance_squared(targetInBuilding, head.position) > 0.0004 {
                head.look(at: targetInBuilding, from: head.position, upVector: SIMD3<Float>(0, 1, 0), relativeTo: record.entity)
            }

            if record.turretFireCooldown <= 0 {
                // DEF-01 双联重机炮错峰三连发高密度金光曳光弹扫射！
                record.turretFireCooldown = 0.86
                record.triggerMuzzleFlash(duration: 0.08)
                fireTurretRailBolt(from: head, toward: nearestUnit.entity, barrelSide: -1.0, parentAnchor: parentAnchor)
                let bKey = ObjectIdentifier(record.entity)
                let uKey = ObjectIdentifier(nearestUnit.entity)
                delayedTurretBursts.append(DelayedTurretBurst(buildingKey: bKey, targetUnitKey: uKey, fireAt: elapsedTime + 0.09, barrelSide: 1.0))
                delayedTurretBursts.append(DelayedTurretBurst(buildingKey: bKey, targetUnitKey: uKey, fireAt: elapsedTime + 0.18, barrelSide: -1.0))
            }
        }
    }

    private func triggerTeslaStrike(
        from startLocal: SIMD3<Float>,
        to endLocal: SIMD3<Float>,
        target: TroopRecord,
        damage: Float,
        parentAnchor: AnchorEntity
    ) {
        let segs = BuildingFactory.makeTeslaLightningBolt(from: startLocal, to: endLocal, parentAnchor: parentAnchor)
        teslaArcs.append(TeslaArcRecord(segments: segs, createdAt: elapsedTime, duration: 0.24))

        // 蓝紫瞬态电弧点光源闪光（高能强光反射月岩与装甲）
        if blastLights.count >= 2, let oldest = blastLights.first {
            oldest.entity.removeFromParent()
            blastLights.removeFirst()
        }
        let lightNode = Entity()
        lightNode.position = endLocal + SIMD3<Float>(0, 0.035, 0)
        lightNode.components.set(PointLightComponent(
            color: UIColor(red: 0.50, green: 0.68, blue: 1.0, alpha: 1),
            intensity: 2650,
            attenuationRadius: 0.88
        ))
        parentAnchor.addChild(lightNode)
        blastLights.append(BlastLightRecord(entity: lightNode, createdAt: elapsedTime, duration: 0.25, peakIntensity: 2650))

        // 发射极与落点双重 iOS 18 GPU 蓝白电弧火花爆发！
        spawnElectricSparkBurstGPU(atLocal: startLocal, color: UIColor(red: 0.55, green: 0.88, blue: 1.0, alpha: 1), count: 22, parentAnchor: parentAnchor)
        spawnElectricSparkBurstGPU(atLocal: endLocal, color: UIColor(red: 0.45, green: 0.72, blue: 1.0, alpha: 1), count: 38, parentAnchor: parentAnchor)

        // 地面电浆扩散环 + 橙色焊花四溅
        let ring = BuildingFactory.makeGroundShockRing(radius: 0.014, color: UIColor(red: 0.45, green: 0.75, blue: 1.0, alpha: 1))
        ring.position = SIMD3<Float>(endLocal.x, 0.006, endLocal.z)
        parentAnchor.addChild(ring)
        groundShockRings.append(GroundShockRingRecord(entity: ring, createdAt: elapsedTime, duration: 0.28, startScale: 0.7, maxScale: 4.8))

        let sparks = BuildingFactory.spawnRicochetSparks(
            at: endLocal,
            normalDir: SIMD3<Float>(0, 1, 0),
            color: .systemOrange,
            parentAnchor: parentAnchor,
            count: 7
        )
        for s in sparks {
            debrisList.append(TimedEntityRecord(entity: s, createdAt: elapsedTime, maxLifetime: 0.9, isFloatingDebris: true))
        }

        // 物理击退微震 + 扣血结算
        var push = endLocal - startLocal
        push.y = 0
        if simd_length_squared(push) > 1e-4 {
            target.entity.position += simd_normalize(push) * 0.012
        }
        let hitWorld = parentAnchor.convert(position: endLocal, to: nil)
        SoundEffectsManager.shared.play(.teslaArcZap, volume: 0.96, minInterval: 0.08)
        applyDamageToUnit(target, amount: damage, hitWorld: hitWorld)
    }

    private func fireTurretRailBolt(from turretHead: Entity, toward targetUnit: ModelEntity, barrelSide: Float = -1.0, parentAnchor: AnchorEntity) {
        let muzzleWorld = turretHead.position(relativeTo: nil) + SIMD3<Float>(0, 0.002, 0)
        let targetWorld = targetUnit.position(relativeTo: nil) + SIMD3<Float>(0, 0.015, 0)
        let dir = simd_normalize(targetWorld - muzzleWorld)
        let rawRight = simd_cross(SIMD3<Float>(0, 1, 0), dir)
        let rightWorld = simd_length_squared(rawRight) > 1e-5 ? simd_normalize(rawRight) : SIMD3<Float>(1, 0, 0)

        let bolt = BuildingFactory.makeTracerBolt(length: 0.048, thickness: 0.0044, color: UIColor(red: 1.0, green: 0.80, blue: 0.34, alpha: 1))
        bolt.name = "RailBolt_\(UUID().uuidString.prefix(5))"
        let startLocal = parentAnchor.convert(position: muzzleWorld + dir * 0.072 + rightWorld * (barrelSide * 0.013), from: nil)
        let aimLocal = parentAnchor.convert(position: targetWorld, from: nil)
        let dirLocal = simd_normalize(aimLocal - startLocal)
        bolt.position = startLocal
        if simd_distance_squared(aimLocal, startLocal) > 0.0001 {
            bolt.look(at: aimLocal, from: startLocal, upVector: SIMD3<Float>(0, 1, 0), relativeTo: parentAnchor)
        }

        // 炮口空气压力冲击环 + 抛壳窗弹出旋转金黄弹壳弹跳月面！
        spawnMuzzleShockRing(atLocal: startLocal, towardLocal: aimLocal, color: UIColor(red: 1.0, green: 0.92, blue: 0.70, alpha: 1), parentAnchor: parentAnchor)
        let breechLocal = parentAnchor.convert(position: muzzleWorld, from: nil)
        let rightLocal = simd_cross(SIMD3<Float>(0, 1, 0), dirLocal)
        let casings = BuildingFactory.spawnShellCasings(at: breechLocal + rightLocal * (barrelSide * 0.028), ejectDir: rightLocal * barrelSide, parentAnchor: parentAnchor, count: 1)
        for c in casings {
            debrisList.append(TimedEntityRecord(entity: c, createdAt: elapsedTime, maxLifetime: 3.4, isFloatingDebris: false))
        }

        let shape = ShapeResource.generateSphere(radius: 0.007)
        bolt.components.set(CollisionComponent(
            shapes: [shape],
            filter: CollisionFilter(
                group: GameCollisionGroup.turretBolt,
                mask: [GameCollisionGroup.troop, GameCollisionGroup.desk, .sceneUnderstanding]
            )
        ))
        bolt.components.set(PhysicsBodyComponent(shapes: [shape], mass: 0.02, mode: .dynamic))
        bolt.components.set(PhysicsMotionComponent())

        parentAnchor.addChild(bolt)
        bolt.physicsMotion?.linearVelocity = dir * 1.32

        let record = ProjectileRecord(entity: bolt, kind: .turretBolt, createdAt: elapsedTime, maxLifetime: 1.5)
        projectiles[ObjectIdentifier(bolt)] = record
        SoundEffectsManager.shared.play(.defTurretAutocannon, volume: 0.76, minInterval: 0.06)
        SoundEffectsManager.shared.playDelayed(.shellCasingClink, delaySeconds: 0.30, volume: 0.42)
    }

    // MARK: - 现代战争 3 兵种协同推进与远程火力

    private func updateAttackingUnits(deltaTime: Float, cameraWorldPosition: SIMD3<Float>, parentAnchor: AnchorEntity) {
        let allUnits = Array(troops.values)

        for unit in allUnits where !unit.isDead {
            unit.attackCooldown = max(0, unit.attackCooldown - deltaTime)
            unit.updateVisuals(deltaTime: deltaTime, cameraWorldPosition: cameraWorldPosition)

            let unitEntity = unit.entity
            // 无人机优先直扑聚变核心，机甲与坦克优先打最近防线
            let target: BuildingRecord?
            if unit.kind == .drone {
                target = buildings.values.first(where: { !$0.isDestroyed && $0.kind == .core })
                    ?? nearestIntactBuilding(to: unitEntity.position, relativeTo: parentAnchor)
            } else {
                target = nearestIntactBuilding(to: unitEntity.position, relativeTo: parentAnchor)
            }
            guard let target = target else { continue }

            let targetPos = target.entity.position(relativeTo: parentAnchor)
            let flatDelta = SIMD3<Float>(targetPos.x - unitEntity.position.x, 0, targetPos.z - unitEntity.position.z)
            let distance = simd_length(flatDelta)
            let engageRange = unit.kind.attackRange

            let lookTarget = SIMD3<Float>(targetPos.x, unitEntity.position.y, targetPos.z)
            if simd_distance_squared(lookTarget, unitEntity.position) > 0.0002 {
                unitEntity.look(at: lookTarget, from: unitEntity.position, upVector: SIMD3<Float>(0, 1, 0), relativeTo: parentAnchor)
            }
            // 若为 Blender 拆件的 MBT-X9 坦克，上部电磁炮塔独立水平追瞄目标建筑
            if let tPivot = unit.turretPivot {
                var aimInBody = unit.bodyPivot.convert(position: targetPos, from: parentAnchor)
                aimInBody.y = tPivot.position.y
                if simd_distance_squared(aimInBody, tPivot.position) > 0.0004 {
                    tPivot.look(at: aimInBody, from: tPivot.position, upVector: SIMD3<Float>(0, 1, 0), relativeTo: unit.bodyPivot)
                }
            }

            if distance > engageRange {
                var moveDir = flatDelta / max(0.0001, distance)
                for other in allUnits where other.id != unit.id && !other.isDead && other.kind == unit.kind {
                    let diff = unitEntity.position - other.entity.position
                    let flatDiff = SIMD3<Float>(diff.x, 0, diff.z)
                    let d = simd_length(flatDiff)
                    if d > 0.0005 && d < 0.048 {
                        moveDir += (flatDiff / d) * ((0.048 - d) / 0.048) * 0.9
                    }
                }

                let normDir = simd_length(moveDir) > 0.001 ? simd_normalize(moveDir) : .zero
                unit.walkPhase += deltaTime * (unit.kind == .mech ? 10.5 : 5.0)
                let nextPos = unitEntity.position + normDir * unit.kind.moveSpeed * deltaTime

                let yHover: Float
                switch unit.kind {
                case .mech:
                    yHover = 0
                    unit.legL?.orientation = simd_quatf(angle: sin(unit.walkPhase) * 0.55, axis: SIMD3<Float>(1, 0, 0))
                    unit.legR?.orientation = simd_quatf(angle: -sin(unit.walkPhase) * 0.55, axis: SIMD3<Float>(1, 0, 0))
                    unit.bodyPivot.position.y = abs(sin(unit.walkPhase)) * 0.003
                case .tank:
                    yHover = unit.kind.cruiseAltitude + sin(unit.walkPhase) * 0.0025
                case .drone:
                    yHover = unit.kind.cruiseAltitude + sin(unit.walkPhase * 1.4) * 0.006
                }

                unitEntity.position = SIMD3<Float>(nextPos.x, yHover, nextPos.z)
            } else if unit.attackCooldown <= 0 {
                unit.attackCooldown = unit.kind.attackInterval
                fireUnitWeapon(from: unit, toward: target, parentAnchor: parentAnchor)
            }
        }
    }

    private func fireUnitWeapon(from unit: TroopRecord, toward target: BuildingRecord, parentAnchor: AnchorEntity) {
        unit.shotIndex += 1
        unit.triggerMuzzleFlash(duration: unit.kind == .tank ? 0.11 : 0.075)

        // VTOL-07 每隔 1 轮向目标齐射 2 发带 GPU 持续螺旋白烟尾迹的制导空地导弹（复刻参考视频 00:20–00:31）！
        if unit.kind == .drone && unit.shotIndex % 2 == 0 {
            launchVTOLSpiralMissileSalvo(from: unit, toward: target, parentAnchor: parentAnchor)
            return
        }

        let isRailTank = (unit.kind == .tank)
        let startWorld = unit.entity.position(relativeTo: nil) + SIMD3<Float>(0, unit.kind == .drone ? -0.010 : (isRailTank ? 0.028 : 0.033), 0)
        // 随机瞄准目标建筑的不同高度（基座/中层/顶层），使偏心碰撞力矩产生更自然的受击摇晃
        let aimHeightOffset = Float.random(in: 0.012...max(0.026, target.totalHeight * 0.78))
        let targetWorld = target.entity.position(relativeTo: nil) + SIMD3<Float>(0, aimHeightOffset, 0)
        let dir = simd_normalize(targetWorld - startWorld)

        let isHeavy = isRailTank
        let color: UIColor = isRailTank
            ? UIColor(red: 0.42, green: 0.92, blue: 1.0, alpha: 1)
            : (unit.kind == .mech ? .systemCyan : .systemYellow)
        let shot = BuildingFactory.makeTracerBolt(
            length: isRailTank ? 0.044 : 0.024,
            thickness: isRailTank ? 0.0056 : 0.0032,
            color: color
        )
        shot.name = "UnitShot_\(UUID().uuidString.prefix(5))"
        let startLocal = parentAnchor.convert(position: startWorld + dir * (isRailTank ? 0.054 : 0.030), from: nil)
        let aimLocal = parentAnchor.convert(position: targetWorld, from: nil)
        shot.position = startLocal
        if simd_distance_squared(aimLocal, startLocal) > 0.0001 {
            shot.look(at: aimLocal, from: startLocal, upVector: SIMD3<Float>(0, 1, 0), relativeTo: parentAnchor)
        }

        // MBT-X9 电磁主炮发射青色空气压力环与电磁啸叫；VTOL-07 机头加特林扫射时从机腹抛落黄铜弹壳雨！
        if isRailTank {
            spawnMuzzleShockRing(atLocal: startLocal, towardLocal: aimLocal, color: .systemCyan, parentAnchor: parentAnchor)
            SoundEffectsManager.shared.play(.mbtRailgun, volume: 0.92, minInterval: 0.12)
        } else if unit.kind == .drone {
            let dirLocal = simd_normalize(aimLocal - startLocal)
            let sideLocal = simd_cross(SIMD3<Float>(0, 1, 0), dirLocal)
            let bellyLocal = parentAnchor.convert(position: startWorld, from: nil)
            let casings = BuildingFactory.spawnShellCasings(at: bellyLocal, ejectDir: sideLocal, parentAnchor: parentAnchor, count: 2)
            for c in casings {
                debrisList.append(TimedEntityRecord(entity: c, createdAt: elapsedTime, maxLifetime: 3.4, isFloatingDebris: false))
            }
            SoundEffectsManager.shared.play(.vtolGatling, volume: 0.62, minInterval: 0.08)
            SoundEffectsManager.shared.playDelayed(.shellCasingClink, delaySeconds: 0.36, volume: 0.42)
        } else {
            SoundEffectsManager.shared.play(.trooperEmRifle, volume: 0.66, minInterval: 0.08)
        }

        let shape = ShapeResource.generateSphere(radius: isHeavy ? 0.0075 : 0.005)
        shot.components.set(CollisionComponent(
            shapes: [shape],
            filter: CollisionFilter(
                group: GameCollisionGroup.unitShot,
                mask: [GameCollisionGroup.building, GameCollisionGroup.desk, .sceneUnderstanding]
            )
        ))
        shot.components.set(PhysicsBodyComponent(shapes: [shape], mass: isHeavy ? 0.025 : 0.012, mode: .dynamic))
        shot.components.set(PhysicsMotionComponent())
        parentAnchor.addChild(shot)
        shot.physicsMotion?.linearVelocity = dir * (isRailTank ? 1.15 : 1.05)

        let rec = ProjectileRecord(
            entity: shot,
            kind: .unitShot(damage: unit.kind.attackDamage, isHeavy: isHeavy),
            createdAt: elapsedTime,
            maxLifetime: 1.4
        )
        projectiles[ObjectIdentifier(shot)] = rec
    }

    /// 发射 VTOL-07 翼下双发对称螺旋白烟尾迹空地导弹（GPU 粒子滞空拉烟 + 烟花火星大爆炸）
    private func launchVTOLSpiralMissileSalvo(from unit: TroopRecord, toward target: BuildingRecord, parentAnchor: AnchorEntity) {
        let unitLocal = unit.entity.position(relativeTo: parentAnchor)
        let targetLocal = target.entity.position(relativeTo: parentAnchor) + SIMD3<Float>(0, max(0.03, target.totalHeight * 0.55), 0)
        var fwd = targetLocal - unitLocal
        fwd.y = 0
        let fwdNorm = simd_length_squared(fwd) > 1e-4 ? simd_normalize(fwd) : SIMD3<Float>(0, 0, -1)
        let rightVec = simd_cross(SIMD3<Float>(0, 1, 0), fwdNorm)
        let dist = simd_distance(unitLocal, targetLocal)
        let baseFlight = TimeInterval(max(0.55, min(1.05, dist / 0.52)))
        let targetKey = ObjectIdentifier(target.entity)

        for (idx, side) in [-1.0 as Float, 1.0 as Float].enumerated() {
            let pylonStart = unitLocal + rightVec * (side * 0.036) + SIMD3<Float>(0, -0.008, 0)
            let rig = BuildingFactory.makeGuidedMissileEntity()
            rig.missile.position = pylonStart
            if simd_distance_squared(targetLocal, pylonStart) > 1e-4 {
                rig.missile.look(at: targetLocal, from: pylonStart, upVector: SIMD3<Float>(0, 1, 0), relativeTo: parentAnchor)
            }
            parentAnchor.addChild(rig.missile)

            let record = GuidedMissileRecord(
                entity: rig.missile,
                contrailNode: rig.contrailNode,
                startLocal: pylonStart,
                targetLocal: targetLocal + SIMD3<Float>(side * 0.014, Float(idx) * 0.012, 0),
                targetBuildingKey: targetKey,
                createdAt: elapsedTime,
                flightDuration: baseFlight + Double(idx) * 0.11,
                spiralRadius: Float.random(in: 0.036...0.056),
                spiralTurns: Float.random(in: 1.55...2.25),
                spiralPhase: side > 0 ? 0.0 : .pi,
                arcLift: Float.random(in: 0.055...0.095),
                damage: unit.kind.attackDamage * 1.15
            )
            guidedMissiles.append(record)
        }
        SoundEffectsManager.shared.play(.missileLaunch, volume: 0.90, minInterval: 0.10)
    }

    // MARK: - 碰撞与伤害结算

    private func handleCollision(entityA: Entity, entityB: Entity) {
        let projA = findProjectileRecord(for: entityA)
        let projB = findProjectileRecord(for: entityB)
        if let proj = projA ?? projB {
            let other = (projA != nil) ? entityB : entityA
            handleProjectileCollision(proj, hitEntity: other)
        }
    }

    private func handleProjectileCollision(_ proj: ProjectileRecord, hitEntity: Entity) {
        guard !proj.hasDetonated else { return }

        switch proj.kind {
        case .cannonShell:
            let struckBuilding = findBuildingRecord(for: hitEntity)
            let hitWorldSurface = (hitEntity.name == "DeskSafetyCollider")
                || (hitEntity.components[CollisionComponent.self]?.filter.group.contains(.sceneUnderstanding) ?? false)
            let struckUnit = findTroopRecord(for: hitEntity)
            guard struckBuilding != nil || hitWorldSurface || struckUnit != nil else { return }
            detonateCannonShell(proj, directTarget: struckBuilding)

        case .turretBolt:
            if let unit = findTroopRecord(for: hitEntity) {
                proj.hasDetonated = true
                let hitWorld = proj.entity.position(relativeTo: nil)
                removeProjectile(proj)
                applyDamageToUnit(unit, amount: 24, hitWorld: hitWorld)
            } else if hitEntity.name == "DeskSafetyCollider" {
                proj.hasDetonated = true
                removeProjectile(proj)
            }

        case .unitShot(let dmg, let isHeavy):
            if let building = findBuildingRecord(for: hitEntity), let anchor = tableAnchorProvider() {
                proj.hasDetonated = true
                let hitWorld = proj.entity.position(relativeTo: nil)
                let hitLocal = anchor.convert(position: hitWorld, from: nil)
                let bLocal = building.entity.position(relativeTo: anchor)
                let surfaceNormal = hitLocal - bLocal
                removeProjectile(proj)

                let sparks = BuildingFactory.spawnRicochetSparks(
                    at: hitLocal,
                    normalDir: surfaceNormal,
                    color: isHeavy ? .systemOrange : .systemYellow,
                    parentAnchor: anchor,
                    count: isHeavy ? 6 : 3
                )
                for s in sparks {
                    debrisList.append(TimedEntityRecord(entity: s, createdAt: elapsedTime, maxLifetime: 0.55, isFloatingDebris: false))
                }
                if isHeavy {
                    spawnFireSmokePuff(
                        atLocal: hitLocal,
                        velocity: SIMD3<Float>(0, 0.08, 0),
                        startScale: 0.65,
                        endScale: 2.2,
                        duration: 0.45,
                        isSmoke: false,
                        color: .systemOrange,
                        parentAnchor: anchor
                    )
                    spawnFireSmokePuff(
                        atLocal: hitLocal + SIMD3<Float>(0, 0.012, 0),
                        velocity: SIMD3<Float>(0, 0.10, 0),
                        startScale: 0.7,
                        endScale: 2.4,
                        duration: 0.95,
                        isSmoke: true,
                        color: UIColor(red: 0.14, green: 0.14, blue: 0.16, alpha: 1),
                        parentAnchor: anchor
                    )
                }
                applyDamage(
                    to: building,
                    amount: dmg,
                    impactFrom: hitWorld,
                    impulseStrength: isHeavy ? 0.095 : 0.048,
                    parentAnchor: anchor
                )
                SoundEffectsManager.shared.play(.emImpactHit, volume: isHeavy ? 0.84 : 0.54, minInterval: 0.07)
            } else if hitEntity.name == "DeskSafetyCollider" {
                proj.hasDetonated = true
                removeProjectile(proj)
            }
        }
    }

    private func detonateCannonShell(_ proj: ProjectileRecord, directTarget: BuildingRecord?) {
        proj.hasDetonated = true
        let impactWorld = proj.entity.position(relativeTo: nil)
        let anchor = tableAnchorProvider()
        removeProjectile(proj)

        guard let parentAnchor = anchor else { return }
        let impactLocal = parentAnchor.convert(position: impactWorld, from: nil)

        spawnCinematicExplosion(
            atLocal: impactLocal,
            intensity: 1.0,
            accentColor: UIColor(red: 1.0, green: 0.52, blue: 0.14, alpha: 1),
            parentAnchor: parentAnchor
        )

        if let direct = directTarget, !direct.isDestroyed {
            applyDamage(to: direct, amount: 68, impactFrom: impactWorld, impulseStrength: 0.17, parentAnchor: parentAnchor)
        }

        let splashRadius: Float = 0.135
        for candidate in Array(buildings.values) where !candidate.isDestroyed {
            if let direct = directTarget, candidate.id == direct.id { continue }
            let dist = simd_distance(candidate.entity.position(relativeTo: nil), impactWorld)
            if dist < splashRadius {
                let falloff = 1.0 - (dist / splashRadius)
                applyDamage(to: candidate, amount: 34 * falloff, impactFrom: impactWorld, impulseStrength: 0.115 * falloff, parentAnchor: parentAnchor)
            }
        }

        HapticManager.shared.explosion()
        SoundEffectsManager.shared.play(.explosionLight, volume: 0.94, minInterval: 0.06)
        SoundEffectsManager.shared.play(.emImpactHit, volume: 0.62, minInterval: 0.08)
        syncCountsToHUD()
    }

    private func applyDamage(
        to record: BuildingRecord,
        amount: Float,
        impactFrom worldOrigin: SIMD3<Float>,
        impulseStrength: Float,
        parentAnchor: AnchorEntity
    ) {
        guard !record.isDestroyed else { return }

        let buildingWorld = record.entity.position(relativeTo: nil)
        var dir = buildingWorld - worldOrigin
        dir.y = max(0.14, dir.y)
        if simd_length_squared(dir) < 1e-5 { dir = SIMD3<Float>(0, 0.35, -1) }
        let worldImpulse = simd_normalize(dir) * impulseStrength

        // 真实偏心物理力矩冲击：将撞击点限定在建筑实体包络内，命中高层会产生更剧烈的摇摆倾覆扭矩
        let rawLocalHit = record.entity.convert(position: worldOrigin, from: nil)
        let halfX = max(0.015, record.footprintSize.x * 0.45)
        let halfZ = max(0.015, record.footprintSize.z * 0.45)
        let minY = -record.footprintSize.y * 0.35
        let maxY = max(0.02, record.totalHeight - record.footprintSize.y * 0.5)
        let clampedLocalHit = SIMD3<Float>(
            min(max(rawLocalHit.x, -halfX), halfX),
            min(max(rawLocalHit.y, minY), maxY),
            min(max(rawLocalHit.z, -halfZ), halfZ)
        )
        let clampedWorldHit = record.entity.convert(position: clampedLocalHit, to: nil)
        record.entity.applyImpulse(worldImpulse, at: clampedWorldHit, relativeTo: nil)

        let wasShieldIntact = (record.energyShield != nil) && !record.isShieldShattered
        let result = record.takeDamage(amount)

        // 若六边形能量护盾刚刚在 < 25% HP 击穿碎裂，触发青白能量玻璃碎裂 GPU 火花爆发！
        if wasShieldIntact && record.isShieldShattered {
            let shieldPos = record.entity.position(relativeTo: parentAnchor) + SIMD3<Float>(0, record.totalHeight * 0.65, 0)
            spawnElectricSparkBurstGPU(atLocal: shieldPos, color: .systemCyan, count: 44, parentAnchor: parentAnchor)
            spawnShockwave(atLocal: shieldPos, parentAnchor: parentAnchor, color: UIColor.systemCyan.withAlphaComponent(0.75), maxScale: 5.0, duration: 0.32)
            SoundEffectsManager.shared.play(.emImpactHit, volume: 0.96, minInterval: 0.05)
        }

        if let detachedTier = result.detachedTier {
            let floatingSlab = BuildingFactory.detachModularTier(detachedTier, from: record.entity, impactOriginWorld: worldOrigin, parentAnchor: parentAnchor)
            debrisList.append(TimedEntityRecord(entity: floatingSlab, createdAt: elapsedTime, maxLifetime: 6.2, isFloatingDebris: true))
            let detachLocal = floatingSlab.position(relativeTo: parentAnchor)
            spawnFireSmokePuff(
                atLocal: detachLocal,
                velocity: SIMD3<Float>(0, 0.11, 0),
                startScale: 0.75,
                endScale: 2.6,
                duration: 1.05,
                isSmoke: true,
                color: UIColor(red: 0.14, green: 0.14, blue: 0.16, alpha: 1),
                parentAnchor: parentAnchor
            )
        }

        if result.wasDestroyed {
            destroyedCount += 1
            let chunks = BuildingFactory.spawnModularCollapse(from: record, impactOriginWorld: worldOrigin, parentAnchor: parentAnchor)
            for chunk in chunks {
                debrisList.append(TimedEntityRecord(entity: chunk, createdAt: elapsedTime, maxLifetime: 6.2, isFloatingDebris: true))
            }

            let blastLocal = record.entity.position(relativeTo: parentAnchor)
            let isCore = (record.kind == .core)
            spawnCinematicExplosion(
                atLocal: blastLocal,
                intensity: isCore ? 1.55 : 1.25,
                accentColor: isCore ? .systemCyan : UIColor(red: 1.0, green: 0.36, blue: 0.10, alpha: 1),
                parentAnchor: parentAnchor
            )

            antiGravityHelper.removeState(for: record.entity)
            buildings.removeValue(forKey: ObjectIdentifier(record.entity))
            record.entity.removeFromParent()

            gameState?.statusMessage = isCore
                ? "聚变指挥核心发生殉爆！敌方防线失能！"
                : "「\(record.kind.rawValue)」已模块化解体坍塌！"
            HapticManager.shared.explosion()
            SoundEffectsManager.shared.play(.explosionHeavy, volume: 1.0, minInterval: 0.08)
            syncCountsToHUD()
        }
    }

    private func applyDamageToUnit(_ unit: TroopRecord, amount: Float, hitWorld: SIMD3<Float>) {
        guard !unit.isDead else { return }
        if let parentAnchor = tableAnchorProvider() {
            let hitLocal = parentAnchor.convert(position: hitWorld, from: nil)
            let sparks = BuildingFactory.spawnRicochetSparks(
                at: hitLocal,
                normalDir: SIMD3<Float>(0, 1, 0),
                color: .systemCyan,
                parentAnchor: parentAnchor,
                count: 5
            )
            for s in sparks {
                debrisList.append(TimedEntityRecord(entity: s, createdAt: elapsedTime, maxLifetime: 0.55, isFloatingDebris: false))
            }
        }

        if unit.takeDamage(amount) {
            eliminatedTroopCount += 1
            if let parentAnchor = tableAnchorProvider() {
                let posLocal = unit.entity.position(relativeTo: parentAnchor)
                spawnCinematicExplosion(
                    atLocal: posLocal,
                    intensity: 0.65,
                    accentColor: .systemOrange,
                    parentAnchor: parentAnchor
                )
            }
            SoundEffectsManager.shared.play(.explosionLight, volume: 0.78, minInterval: 0.08)
            troops.removeValue(forKey: ObjectIdentifier(unit.entity))
            unit.entity.removeFromParent()
            syncCountsToHUD()
        }
    }

    // MARK: - 弹道预览与冲击波

    private func setupTrajectoryPreview(in arView: ARView) {
        let anchor = AnchorEntity(world: .zero)
        anchor.name = "BallisticTrajectoryPreview"
        var dots: [ModelEntity] = []
        for idx in 0..<trajectoryDotCount {
            let isLast = (idx == trajectoryDotCount - 1)
            let radius: Float = isLast ? 0.007 : 0.0045
            let color = isLast ? UIColor.systemRed.withAlphaComponent(0.92) : UIColor.systemOrange.withAlphaComponent(0.8)
            let dot = ModelEntity(mesh: .generateSphere(radius: radius), materials: [UnlitMaterial(color: color)])
            dot.isEnabled = false
            anchor.addChild(dot)
            dots.append(dot)
        }
        arView.scene.addAnchor(anchor)
        trajectoryAnchor = anchor
        trajectoryDots = dots
    }

    private func updateTrajectoryPreview(arView: ARView) {
        guard let gameState = gameState else { return }
        let shouldShow = (gameState.mode == .attack)
            && gameState.canControlAttack
            && gameState.hasTableAnchor
            && !gameState.matchPhase.isFinished
            && (gameState.remainingShells > 0 || gameState.infiniteAmmoSandbox)

        guard shouldShow else {
            for dot in trajectoryDots where dot.isEnabled { dot.isEnabled = false }
            return
        }

        let startWorld = computeCannonMuzzleWorldPosition(from: arView)
        let targetWorld = resolveAimTargetWorld(explicitTarget: nil, startWorld: startWorld, arView: arView, aimAssist: gameState.aimAssistEnabled)
        let flightTime = antiGravityHelper.recommendedFlightTime(from: startWorld, to: targetWorld)
        let velocity = antiGravityHelper.solveBallisticVelocity(from: startWorld, to: targetWorld, flightTime: flightTime)
        let samples = antiGravityHelper.sampleBallisticTrajectory(from: startWorld, initialVelocity: velocity, totalTime: flightTime, sampleCount: trajectoryDots.count)

        for (index, dot) in trajectoryDots.enumerated() where index < samples.count {
            dot.position = samples[index]
            dot.isEnabled = true
        }
    }

    private func spawnShockwave(atLocal localPos: SIMD3<Float>, parentAnchor: AnchorEntity, color: UIColor, maxScale: Float, duration: TimeInterval) {
        let sphere = ModelEntity(mesh: .generateSphere(radius: 0.012), materials: [UnlitMaterial(color: color)])
        sphere.position = localPos
        sphere.scale = SIMD3<Float>(repeating: 0.35)
        parentAnchor.addChild(sphere)
        shockwaves.append(ShockwaveVFXRecord(entity: sphere, createdAt: elapsedTime, duration: duration, maxScale: maxScale))
    }

    /// 电影级多段式真实爆炸：瞬态动态点光源闪爆 + 多叶翻腾火球 + 上升焦黑烟柱 + 贴地扩散冲击环 + 焦黑弹坑 + 二次气浪掀飞碎石
    private func spawnCinematicExplosion(
        atLocal localPos: SIMD3<Float>,
        intensity: Float,
        accentColor: UIColor,
        parentAnchor: AnchorEntity
    ) {
        // 1. iOS 18 RealityKit GPU 电影级三重粒子系统（白炽火球 + 68+ 烟花抛物线火花瀑布 + 滞空翻腾黑烟柱）
        let gpuFireball = Entity()
        gpuFireball.position = localPos + SIMD3<Float>(0, 0.015, 0)
        gpuFireball.components.set(BuildingFactory.makeFireballEmitter(intensity: intensity, accentColor: accentColor))
        parentAnchor.addChild(gpuFireball)
        gpuParticleHolders.append(TimedGPUParticleRecord(entity: gpuFireball, createdAt: elapsedTime, maxLifetime: 0.9))

        let gpuSparks = Entity()
        gpuSparks.position = localPos + SIMD3<Float>(0, 0.018, 0)
        gpuSparks.components.set(BuildingFactory.makeFireworkSparksEmitter(intensity: intensity))
        parentAnchor.addChild(gpuSparks)
        gpuParticleHolders.append(TimedGPUParticleRecord(entity: gpuSparks, createdAt: elapsedTime, maxLifetime: 1.6))

        let gpuSmoke = Entity()
        gpuSmoke.position = localPos + SIMD3<Float>(0, 0.020, 0)
        gpuSmoke.components.set(BuildingFactory.makeBlackSmokeEmitter(intensity: intensity))
        parentAnchor.addChild(gpuSmoke)
        gpuParticleHolders.append(TimedGPUParticleRecord(entity: gpuSmoke, createdAt: elapsedTime, maxLifetime: 3.6))

        // 2. 瞬态动态点光源（真实照亮周围建筑和桌面，限制最多 2 盏并发）
        if blastLights.count >= 2, let oldest = blastLights.first {
            oldest.entity.removeFromParent()
            blastLights.removeFirst()
        }
        let lightNode = Entity()
        lightNode.position = localPos + SIMD3<Float>(0, 0.042, 0)
        let peakLumens: Float = 1750.0 * intensity
        lightNode.components.set(PointLightComponent(
            color: accentColor,
            intensity: peakLumens,
            attenuationRadius: min(1.15, 0.65 * intensity)
        ))
        parentAnchor.addChild(lightNode)
        blastLights.append(BlastLightRecord(
            entity: lightNode,
            createdAt: elapsedTime,
            duration: TimeInterval(0.28 + 0.08 * intensity),
            peakIntensity: peakLumens
        ))

        // 2. 白炽核心闪光 + 外层爆轰球壳
        spawnShockwave(
            atLocal: localPos,
            parentAnchor: parentAnchor,
            color: UIColor(red: 1.0, green: 0.97, blue: 0.85, alpha: 0.92),
            maxScale: 3.6 * intensity,
            duration: 0.14
        )
        spawnShockwave(
            atLocal: localPos,
            parentAnchor: parentAnchor,
            color: accentColor.withAlphaComponent(0.65),
            maxScale: 6.4 * intensity,
            duration: 0.30
        )

        // 3. 贴地水平高速扩张压力波光环
        let ring = BuildingFactory.makeGroundShockRing(radius: 0.016, color: accentColor)
        ring.position = SIMD3<Float>(localPos.x, 0.008, localPos.z)
        parentAnchor.addChild(ring)
        groundShockRings.append(GroundShockRingRecord(
            entity: ring,
            createdAt: elapsedTime,
            duration: TimeInterval(0.32 + 0.10 * intensity),
            startScale: 0.7,
            maxScale: 7.8 * intensity
        ))

        // 4. 焦黑弹坑贴花（最多保留 16 个，18 秒后自动消散）
        if intensity >= 0.85 {
            if scorchDecals.count >= 16, let oldest = scorchDecals.first {
                oldest.entity.removeFromParent()
                scorchDecals.removeFirst()
            }
            let decal = BuildingFactory.makeScorchDecal(
                at: localPos,
                radius: 0.048 * intensity,
                parentAnchor: parentAnchor
            )
            scorchDecals.append(ScorchDecalRecord(entity: decal, createdAt: elapsedTime, maxLifetime: 18.0))
        }

        // 5. 多叶翻腾火球（黄白 -> 炽橙 -> 深红）
        let fireCount = max(3, Int(round(5.0 * intensity)))
        let firePalette: [UIColor] = [
            UIColor(red: 1.0, green: 0.90, blue: 0.36, alpha: 1),
            UIColor(red: 1.0, green: 0.48, blue: 0.10, alpha: 1),
            UIColor(red: 0.92, green: 0.22, blue: 0.06, alpha: 1),
            accentColor
        ]
        for _ in 0..<fireCount {
            let spread = SIMD3<Float>(
                Float.random(in: -0.025...0.025) * intensity,
                Float.random(in: 0.004...0.028) * intensity,
                Float.random(in: -0.025...0.025) * intensity
            )
            let vel = SIMD3<Float>(
                Float.random(in: -0.14...0.14) * intensity,
                Float.random(in: 0.11...0.24) * intensity,
                Float.random(in: -0.14...0.14) * intensity
            )
            spawnFireSmokePuff(
                atLocal: localPos + spread,
                velocity: vel,
                startScale: Float.random(in: 0.75...1.2) * intensity,
                endScale: Float.random(in: 2.3...3.5) * intensity,
                duration: Float.random(in: 0.32...0.54),
                isSmoke: false,
                color: firePalette.randomElement() ?? .systemOrange,
                parentAnchor: parentAnchor
            )
        }

        // 6. 滚滚上升的焦黑烟柱（滞空更久、缓慢膨胀消散）
        let smokeCount = max(3, Int(round(5.0 * intensity)))
        for _ in 0..<smokeCount {
            let spread = SIMD3<Float>(
                Float.random(in: -0.028...0.028) * intensity,
                Float.random(in: 0.012...0.042) * intensity,
                Float.random(in: -0.028...0.028) * intensity
            )
            let vel = SIMD3<Float>(
                Float.random(in: -0.055...0.055) * intensity,
                Float.random(in: 0.085...0.175) * intensity,
                Float.random(in: -0.055...0.055) * intensity
            )
            spawnFireSmokePuff(
                atLocal: localPos + spread,
                velocity: vel,
                startScale: Float.random(in: 0.9...1.4) * intensity,
                endScale: Float.random(in: 3.2...4.8) * intensity,
                duration: Float.random(in: 1.05...1.65),
                isSmoke: true,
                color: UIColor(red: 0.10, green: 0.10, blue: 0.12, alpha: 1),
                parentAnchor: parentAnchor
            )
        }

        // 7. 金属弹跳炙热火花针
        let sparkCount = max(5, Int(round(9.0 * intensity)))
        let sparks = BuildingFactory.spawnRicochetSparks(
            at: localPos,
            normalDir: SIMD3<Float>(0, 1, 0),
            color: accentColor,
            parentAnchor: parentAnchor,
            count: sparkCount
        )
        for spark in sparks {
            debrisList.append(TimedEntityRecord(entity: spark, createdAt: elapsedTime, maxLifetime: 1.15, isFloatingDebris: true))
        }

        // 8. 二次气浪物理交互：把爆炸半径内散落在桌面的碎砖/楼板再次掀飞翻滚！
        let blastWaveRadius: Float = 0.24 * intensity
        for item in debrisList where item.isFloatingDebris {
            guard item.entity.parent === parentAnchor else { continue }
            let pos = item.entity.position
            let delta = pos - localPos
            let dist = simd_length(delta)
            if dist > 0.004 && dist < blastWaveRadius {
                let falloff = 1.0 - (dist / blastWaveRadius)
                let pushDir = simd_normalize(SIMD3<Float>(delta.x, max(0.35, delta.y + 0.08), delta.z))
                item.entity.applyLinearImpulse(pushDir * (0.045 * intensity * falloff), relativeTo: parentAnchor)
                item.entity.applyAngularImpulse(
                    SIMD3<Float>(Float.random(in: -0.003...0.003), Float.random(in: -0.003...0.003), Float.random(in: -0.003...0.003)),
                    relativeTo: parentAnchor
                )
            }
        }
    }

    private func spawnFireSmokePuff(
        atLocal localPos: SIMD3<Float>,
        velocity: SIMD3<Float>,
        startScale: Float,
        endScale: Float,
        duration: Float,
        isSmoke: Bool,
        color: UIColor,
        parentAnchor: AnchorEntity
    ) {
        // 粒子池硬上限保护，防止极端连射时内存上涨
        if fireSmokePuffs.count >= 64, let oldest = fireSmokePuffs.first {
            oldest.entity.removeFromParent()
            fireSmokePuffs.removeFirst()
        }
        let libs = TacticalMaterialLibrary.shared
        let mat: Material = isSmoke
            ? libs.smokeMaterial(darkness: CGFloat.random(in: 0.08...0.16), opacity: 0.65)
            : libs.fireballMaterial(color: color, intensity: 3.0, opacity: 0.90)

        let puff = ModelEntity(mesh: .generateSphere(radius: 0.011), materials: [mat])
        puff.position = localPos
        puff.scale = SIMD3<Float>(repeating: startScale)
        parentAnchor.addChild(puff)
        fireSmokePuffs.append(FireSmokePuffRecord(
            entity: puff,
            createdAt: elapsedTime,
            duration: TimeInterval(duration),
            velocity: velocity,
            startScale: startScale,
            endScale: endScale,
            isSmoke: isSmoke
        ))
    }

    private func updateShockwaves() {
        shockwaves.removeAll { wave in
            let age = elapsedTime - wave.createdAt
            if age >= wave.duration {
                wave.entity.removeFromParent()
                return true
            }
            let progress = Float(age / max(0.05, wave.duration))
            let eased = 1.0 - pow(1.0 - progress, 2.0)
            wave.entity.scale = SIMD3<Float>(repeating: 0.35 + (wave.maxScale - 0.35) * eased)
            return false
        }
    }

    private func spawnMuzzleShockRing(
        atLocal localPos: SIMD3<Float>,
        towardLocal aimPos: SIMD3<Float>,
        color: UIColor,
        parentAnchor: AnchorEntity
    ) {
        let ring = BuildingFactory.makeMuzzleShockRing(radius: 0.010, color: color)
        ring.position = localPos
        let dir = simd_distance_squared(aimPos, localPos) > 1e-4 ? simd_normalize(aimPos - localPos) : SIMD3<Float>(0, 0, -1)
        if simd_distance_squared(aimPos, localPos) > 1e-4 {
            ring.look(at: aimPos, from: localPos, upVector: SIMD3<Float>(0, 1, 0), relativeTo: parentAnchor)
        }
        parentAnchor.addChild(ring)
        muzzleRings.append(MuzzleRingRecord(entity: ring, direction: dir, createdAt: elapsedTime, duration: 0.19, maxScale: 3.2))
    }

    private func updateCinematicVFX(deltaTime: Float) {
        // 1. 翻腾火球与上升黑烟柱
        fireSmokePuffs.removeAll { puff in
            let age = elapsedTime - puff.createdAt
            if age >= puff.duration {
                puff.entity.removeFromParent()
                return true
            }
            let t = Float(age / max(0.05, puff.duration))
            let drag = max(0.15, 1.0 - t * 0.72)
            puff.entity.position += puff.velocity * (deltaTime * drag)
            if puff.isSmoke {
                let grow = puff.startScale + (puff.endScale - puff.startScale) * (1.0 - pow(1.0 - t, 2.0))
                let fade = t > 0.65 ? max(0.05, 1.0 - (t - 0.65) / 0.35) : 1.0
                puff.entity.scale = SIMD3<Float>(repeating: grow * fade)
            } else {
                let peak = sin(min(1.0, t) * .pi)
                let s = puff.startScale * (1.0 - t) + puff.endScale * peak
                puff.entity.scale = SIMD3<Float>(repeating: max(0.05, s))
            }
            return false
        }

        // 2. 贴地扩散压力环
        groundShockRings.removeAll { ring in
            let age = elapsedTime - ring.createdAt
            if age >= ring.duration {
                ring.entity.removeFromParent()
                return true
            }
            let t = Float(age / max(0.05, ring.duration))
            let eased = 1.0 - pow(1.0 - t, 3.0)
            let s = ring.startScale + (ring.maxScale - ring.startScale) * eased
            let yFlatten = max(0.15, 1.0 - t * 0.85)
            ring.entity.scale = SIMD3<Float>(s, yFlatten, s)
            return false
        }

        // 3. 瞬态爆炸与电弧动态点光源二次衰减
        blastLights.removeAll { light in
            let age = elapsedTime - light.createdAt
            if age >= light.duration {
                light.entity.removeFromParent()
                return true
            }
            let t = Float(age / max(0.04, light.duration))
            let decay = pow(max(0, 1.0 - t), 2.0)
            light.entity.components[PointLightComponent.self]?.intensity = light.peakIntensity * decay
            return false
        }

        // 4. 炮口空气压力冲击环急速扩张消散
        muzzleRings.removeAll { ring in
            let age = elapsedTime - ring.createdAt
            if age >= ring.duration {
                ring.entity.removeFromParent()
                return true
            }
            let t = Float(age / max(0.04, ring.duration))
            ring.entity.position += ring.direction * (deltaTime * 0.14)
            let s = 0.65 + (ring.maxScale - 0.65) * (1.0 - pow(1.0 - t, 2.0))
            ring.entity.scale = SIMD3<Float>(s, s, max(0.15, 1.0 - t * 0.7))
            return false
        }

        // 5. 特斯拉立体分支闪电链闪烁衰减
        teslaArcs.removeAll { arc in
            let age = elapsedTime - arc.createdAt
            if age >= arc.duration {
                for seg in arc.segments { seg.removeFromParent() }
                return true
            }
            let visible = (age < arc.duration * 0.75) ? (Int(age * 60) % 2 == 0 || true) : (Int(age * 40) % 2 == 0)
            for seg in arc.segments { seg.isEnabled = visible }
            return false
        }

        // 6. 过期 GPU 粒子发射器清理（烟花火星 / 黑烟柱 / 脱离滞空导弹白烟尾迹）
        gpuParticleHolders.removeAll { holder in
            if elapsedTime - holder.createdAt >= holder.maxLifetime {
                holder.entity.removeFromParent()
                return true
            }
            return false
        }
    }

    private func spawnElectricSparkBurstGPU(atLocal localPos: SIMD3<Float>, color: UIColor, count: Int, parentAnchor: AnchorEntity) {
        let node = Entity()
        node.position = localPos
        node.components.set(BuildingFactory.makeElectricSparkBurstEmitter(color: color, count: count))
        parentAnchor.addChild(node)
        gpuParticleHolders.append(TimedGPUParticleRecord(entity: node, createdAt: elapsedTime, maxLifetime: 1.0))
    }

    /// 推进全息青光空降牵引光柱动画（复刻参考视频 00:12–00:17：建筑穿过全息光柱着陆 + 激光环上下扫描）
    private func updateDropInAnimations(parentAnchor: AnchorEntity) {
        dropInAnimations.removeAll { anim in
            guard !anim.building.isDestroyed, anim.building.entity.parent === parentAnchor else {
                anim.beamRoot.removeFromParent()
                return true
            }
            let age = elapsedTime - anim.createdAt
            let t = Float(min(1.0, max(0.0, age / max(0.05, anim.duration))))
            let eased = 1.0 - pow(1.0 - t, 3.0)
            anim.building.entity.position = SIMD3<Float>(
                anim.building.restLocalPosition.x,
                anim.startY + (anim.targetY - anim.startY) * eased,
                anim.building.restLocalPosition.z
            )
            // 扫描环随建筑高速下扫并微微旋转
            let scanY = max(0.008, (anim.startY - anim.targetY) * (1.0 - eased) + 0.025 + sin(t * .pi * 3.0) * 0.018)
            anim.scanRing.position.y = scanY
            anim.scanRing.orientation = simd_quatf(angle: t * .pi * 4.0, axis: SIMD3<Float>(0, 1, 0))

            if t >= 1.0 {
                anim.building.entity.position = anim.building.restLocalPosition
                anim.building.entity.physicsBody?.mode = .dynamic
                anim.building.entity.physicsMotion?.linearVelocity = .zero
                anim.building.entity.physicsMotion?.angularVelocity = .zero
                anim.beamRoot.removeFromParent()

                // 落地瞬间释放一圈青色液压锁止波纹
                let ring = BuildingFactory.makeGroundShockRing(radius: 0.018, color: .systemCyan)
                ring.position = SIMD3<Float>(anim.building.restLocalPosition.x, 0.007, anim.building.restLocalPosition.z)
                parentAnchor.addChild(ring)
                groundShockRings.append(GroundShockRingRecord(entity: ring, createdAt: elapsedTime, duration: 0.34, startScale: 0.8, maxScale: 5.5))
                return true
            }
            return false
        }
    }

    /// 推进 VTOL-07 螺旋制导白烟尾迹空地导弹（精准追踪目标建筑、绘制 3D 螺旋白烟、撞击后烟带滞空 2.4s！）
    private func updateGuidedMissiles(deltaTime: Float, parentAnchor: AnchorEntity) {
        guidedMissiles.removeAll { m in
            guard !m.hasDetonated else { return true }
            if let key = m.targetBuildingKey, let b = buildings[key], !b.isDestroyed {
                m.targetLocal = b.entity.position(relativeTo: parentAnchor) + SIMD3<Float>(0, max(0.028, b.totalHeight * 0.52), 0)
            }

            let age = elapsedTime - m.createdAt
            let t = Float(min(1.0, max(0.0, age / max(0.08, m.flightDuration))))

            func sampleSpiralPos(at frac: Float) -> SIMD3<Float> {
                let delta = m.targetLocal - m.startLocal
                let base = m.startLocal + delta * frac + SIMD3<Float>(0, sin(frac * .pi) * m.arcLift, 0)
                let fwd = simd_length_squared(delta) > 1e-5 ? simd_normalize(delta) : SIMD3<Float>(0, 0, -1)
                let refUp: SIMD3<Float> = abs(fwd.y) > 0.92 ? SIMD3<Float>(1, 0, 0) : SIMD3<Float>(0, 1, 0)
                let right = simd_normalize(simd_cross(refUp, fwd))
                let orthoUp = simd_normalize(simd_cross(fwd, right))
                let env = sin(frac * .pi)
                let ang = m.spiralPhase + frac * m.spiralTurns * 2.0 * .pi
                return base + (right * cos(ang) + orthoUp * sin(ang)) * (m.spiralRadius * env)
            }

            let curPos = sampleSpiralPos(at: t)
            let aheadPos = sampleSpiralPos(at: min(1.0, t + 0.04))
            m.entity.position = curPos
            if simd_distance_squared(aheadPos, curPos) > 1e-6 {
                m.entity.look(at: aheadPos, from: curPos, upVector: SIMD3<Float>(0, 1, 0), relativeTo: parentAnchor)
            }

            if t >= 1.0 {
                m.hasDetonated = true
                // 脱离 GPU 白烟尾迹发射器并关闭新粒子出生，让已拉出的 3D 螺旋白烟带完整滞空 2.4 秒缓缓消散！
                m.contrailNode.setParent(parentAnchor, preservingWorldTransform: true)
                m.contrailNode.components[ParticleEmitterComponent.self]?.isEmitting = false
                gpuParticleHolders.append(TimedGPUParticleRecord(entity: m.contrailNode, createdAt: elapsedTime, maxLifetime: 2.5))
                m.entity.removeFromParent()

                // 导弹命中引爆：电影级烟花火星瀑布 + 火球 + 滞空黑烟柱 + 范围溅射伤害
                spawnCinematicExplosion(
                    atLocal: curPos,
                    intensity: 1.08,
                    accentColor: UIColor(red: 1.0, green: 0.48, blue: 0.12, alpha: 1),
                    parentAnchor: parentAnchor
                )
                let impactWorld = parentAnchor.convert(position: curPos, to: nil)
                if let key = m.targetBuildingKey, let b = buildings[key], !b.isDestroyed {
                    applyDamage(to: b, amount: m.damage, impactFrom: impactWorld, impulseStrength: 0.12, parentAnchor: parentAnchor)
                }
                for candidate in Array(buildings.values) where !candidate.isDestroyed {
                    if let key = m.targetBuildingKey, ObjectIdentifier(candidate.entity) == key { continue }
                    let dist = simd_distance(candidate.entity.position(relativeTo: parentAnchor), curPos)
                    if dist < 0.12 {
                        let falloff = 1.0 - (dist / 0.12)
                        applyDamage(to: candidate, amount: m.damage * 0.45 * falloff, impactFrom: impactWorld, impulseStrength: 0.07 * falloff, parentAnchor: parentAnchor)
                    }
                }
                HapticManager.shared.explosion()
                SoundEffectsManager.shared.play(.explosionLight, volume: 0.88, minInterval: 0.07)
                return true
            }
            return false
        }
    }

    /// 推进 DEF-01 双联重机炮错峰三连发曳光弹
    private func updateDelayedTurretBursts(parentAnchor: AnchorEntity) {
        delayedTurretBursts.removeAll { burst in
            guard elapsedTime >= burst.fireAt else { return false }
            if let building = buildings[burst.buildingKey], !building.isDestroyed,
               let head = building.turretHead,
               let unit = troops[burst.targetUnitKey], !unit.isDead {
                building.triggerMuzzleFlash(duration: 0.07)
                fireTurretRailBolt(from: head, toward: unit.entity, barrelSide: burst.barrelSide, parentAnchor: parentAnchor)
            }
            return true
        }
    }

    private func clearTransientVFX() {
        for wave in shockwaves { wave.entity.removeFromParent() }
        shockwaves.removeAll()
        for puff in fireSmokePuffs { puff.entity.removeFromParent() }
        fireSmokePuffs.removeAll()
        for ring in groundShockRings { ring.entity.removeFromParent() }
        groundShockRings.removeAll()
        for light in blastLights { light.entity.removeFromParent() }
        blastLights.removeAll()
        for decal in scorchDecals { decal.entity.removeFromParent() }
        scorchDecals.removeAll()
        for ring in muzzleRings { ring.entity.removeFromParent() }
        muzzleRings.removeAll()
        for arc in teslaArcs { for seg in arc.segments { seg.removeFromParent() } }
        teslaArcs.removeAll()
        for anim in dropInAnimations {
            anim.building.entity.position = anim.building.restLocalPosition
            anim.building.entity.physicsBody?.mode = .dynamic
            anim.beamRoot.removeFromParent()
        }
        dropInAnimations.removeAll()
        for m in guidedMissiles { m.entity.removeFromParent() }
        guidedMissiles.removeAll()
        for holder in gpuParticleHolders { holder.entity.removeFromParent() }
        gpuParticleHolders.removeAll()
        delayedTurretBursts.removeAll()
    }

    // MARK: - 倒计时与胜负判定

    private func updateMatchClockAndEvaluateOutcome(deltaTime: Float) {
        guard let gameState = gameState, gameState.matchPhase == .fighting else { return }

        roundElapsedSeconds += deltaTime
        roundTimerAccumulator += deltaTime
        if roundTimerAccumulator >= 1.0 {
            let wholeSeconds = Int(roundTimerAccumulator)
            roundTimerAccumulator -= Float(wholeSeconds)
            if !gameState.infiniteAmmoSandbox {
                gameState.roundTimeRemaining = max(0, gameState.roundTimeRemaining - wholeSeconds)
            }
        }

        let intactBuildings = buildings.values.filter { !$0.isDestroyed }
        let intactCores = intactBuildings.filter { $0.kind == .core }
        let activeCannonShells = projectiles.values.filter {
            if case .cannonShell = $0.kind, !$0.hasDetonated { return true }
            return false
        }.count

        if battleStartedWithCores && intactCores.isEmpty {
            finishMatch(phase: .attackerVictory(reason: "防守方聚变指挥核心已全部摧毁，防线彻底瓦解！"), remainingCores: 0)
            return
        }
        if intactBuildings.isEmpty {
            finishMatch(phase: .attackerVictory(reason: "防守方所有桌面军事设施已全数摧毁！"), remainingCores: 0)
            return
        }
        if !gameState.infiniteAmmoSandbox && gameState.roundTimeRemaining <= 0 {
            finishMatch(phase: .defenderVictory(reason: "攻防倒计时结束，装甲防线成功守住核心！"), remainingCores: intactCores.count)
            return
        }

        let outOfResources = !gameState.infiniteAmmoSandbox
            && gameState.remainingShells <= 0
            && gameState.remainingTroopReserves <= 0
            && troops.isEmpty
            && activeCannonShells == 0
        if outOfResources {
            finishMatch(phase: .defenderVictory(reason: "进攻方兵力与高爆炮弹耗尽，防守方获胜！"), remainingCores: intactCores.count)
        }
    }

    private func finishMatch(phase: MatchPhase, remainingCores: Int) {
        guard let gameState = gameState else { return }
        gameState.matchPhase = phase
        gameState.matchSummary = MatchSummary(
            destroyedBuildings: destroyedCount,
            initialBuildings: max(initialBattleBuildingCount, destroyedCount + buildings.count),
            eliminatedTroops: eliminatedTroopCount,
            shotsFired: shotsFiredInRound,
            elapsedSeconds: max(1, Int(roundElapsedSeconds)),
            remainingCoreCount: remainingCores
        )
        gameState.statusMessage = "\(phase.winnerTitle)：\(phase.outcomeReason)"
        if case .attackerVictory = phase {
            HapticManager.shared.success()
            SoundEffectsManager.shared.play(.victory, volume: 0.92, minInterval: 0.2)
        } else {
            HapticManager.shared.defeat()
            SoundEffectsManager.shared.play(.defeat, volume: 0.92, minInterval: 0.2)
        }
        syncCountsToHUD()
    }

    // MARK: - 实体查找、清理与 HUD 同步

    private func computeCannonMuzzleWorldPosition(from arView: ARView) -> SIMD3<Float> {
        let cam = arView.cameraTransform
        let forward = simd_normalize(-cam.matrix.columns.2.xyz)
        let up = simd_normalize(cam.matrix.columns.1.xyz)
        return cam.translation + forward * 0.16 - up * 0.032
    }

    private func resolveAimTargetWorld(explicitTarget: SIMD3<Float>?, startWorld: SIMD3<Float>, arView: ARView, aimAssist: Bool) -> SIMD3<Float> {
        let baseAim = explicitTarget ?? screenCenterAimProvider()
        if let aimPoint = baseAim {
            if aimAssist, let snapBuilding = nearestIntactBuilding(to: aimPoint, relativeTo: nil) {
                let buildingWorld = snapBuilding.entity.position(relativeTo: nil)
                if simd_distance(buildingWorld, aimPoint) <= 0.09 {
                    return buildingWorld + SIMD3<Float>(0, 0.025, 0)
                }
            }
            return aimPoint
        }
        if aimAssist, let nearest = nearestIntactBuilding(to: startWorld, relativeTo: nil) {
            return nearest.entity.position(relativeTo: nil) + SIMD3<Float>(0, 0.025, 0)
        }
        let forward = simd_normalize(-arView.cameraTransform.matrix.columns.2.xyz)
        return startWorld + forward * 0.72 + SIMD3<Float>(0, -0.08, 0)
    }

    private func findBuildingRecord(for entity: Entity) -> BuildingRecord? {
        var current: Entity? = entity
        while let node = current {
            if let found = buildings[ObjectIdentifier(node)] { return found }
            current = node.parent
        }
        return nil
    }

    private func findTroopRecord(for entity: Entity) -> TroopRecord? {
        var current: Entity? = entity
        while let node = current {
            if let found = troops[ObjectIdentifier(node)] { return found }
            current = node.parent
        }
        return nil
    }

    private func findProjectileRecord(for entity: Entity) -> ProjectileRecord? {
        var current: Entity? = entity
        while let node = current {
            if let found = projectiles[ObjectIdentifier(node)] { return found }
            current = node.parent
        }
        return nil
    }

    private func removeProjectile(_ proj: ProjectileRecord) {
        projectiles.removeValue(forKey: ObjectIdentifier(proj.entity))
        proj.entity.removeFromParent()
    }

    private func nearestIntactBuilding(to position: SIMD3<Float>, relativeTo reference: Entity?) -> BuildingRecord? {
        buildings.values
            .filter { !$0.isDestroyed }
            .min {
                simd_distance_squared($0.entity.position(relativeTo: reference), position)
                    < simd_distance_squared($1.entity.position(relativeTo: reference), position)
            }
    }

    private func cleanupExpiredEntities() {
        var projChanged = false
        let expiredProjKeys = projectiles.compactMap { key, item -> ObjectIdentifier? in
            if elapsedTime - item.createdAt > item.maxLifetime {
                item.entity.removeFromParent()
                return key
            }
            return nil
        }
        for key in expiredProjKeys {
            projectiles.removeValue(forKey: key)
            projChanged = true
        }

        debrisList.removeAll { item in
            if elapsedTime - item.createdAt > item.maxLifetime {
                item.entity.removeFromParent()
                return true
            }
            return false
        }

        scorchDecals.removeAll { decal in
            if elapsedTime - decal.createdAt > decal.maxLifetime {
                decal.entity.removeFromParent()
                return true
            }
            return false
        }
        if projChanged { syncCountsToHUD() }
    }

    private func syncCountsToHUD() {
        guard let gameState = gameState else { return }
        let intact = buildings.values.filter { !$0.isDestroyed }
        gameState.buildingCount = intact.count
        gameState.coreCount = intact.filter { $0.kind == .core }.count
        gameState.destroyedBuildingCount = destroyedCount
        gameState.activeTroopCount = troops.values.filter { !$0.isDead }.count
        gameState.eliminatedTroopCount = eliminatedTroopCount
        gameState.activeProjectileCount = projectiles.count
    }
}

private extension SIMD4 where Scalar == Float {
    var xyz: SIMD3<Float> { SIMD3<Float>(x, y, z) }
}
