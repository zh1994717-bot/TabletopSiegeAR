import Foundation
import ARKit
import RealityKit
import UIKit

/// AR 会话与 LiDAR 场景重建管理器
/// 负责配置 ARWorldTrackingConfiguration、启用 LiDAR 场景网格重建与遮挡/物理碰撞、
/// 实时桌面倾角探测、扫描准星预览，以及桌面主战场锚定与安全防穿透碰撞底板。
@MainActor
final class ARSessionManager: NSObject, ARSessionDelegate {
    private(set) weak var arView: ARView?
    private weak var gameState: GameState?

    /// 当前追踪到的 LiDAR 网格锚点与水平平面锚点集合
    private var meshAnchorIDs: Set<UUID> = []
    private var planeAnchorIDs: Set<UUID> = []

    /// 桌面主战场锚点（所有建筑、士兵、炮弹与战术边界均挂载于此坐标系）
    private(set) var tableAnchor: AnchorEntity?

    /// 扫描模式下的实时 3D 桌面预览准星锚点
    private var scanReticleAnchor: AnchorEntity?
    private var scanReticleBars: [ModelEntity] = []
    private var isReticleHighlighted: Bool = false
    private let reticleReadyMaterial = UnlitMaterial(color: UIColor.systemGreen.withAlphaComponent(0.92))
    private let reticleSearchingMaterial = UnlitMaterial(color: UIColor.systemCyan.withAlphaComponent(0.75))

    /// 战场 3D 雕刻月球岩石沙盘实体（战斗全程保持可见）与辅助战术环
    private var lunarDioramaEntity: Entity?
    private var arenaGuideEntity: Entity?

    /// 3D 月球岩石沙盘台面厚度（米）：底面紧贴真实桌面，上表面 playable y = 0，避免被 LiDAR 桌面遮挡裁切
    static let dioramaDeckThickness: Float = 0.042

    /// 已锁定桌面的世界法向量（用于计算桌面真实倾角及反重力防滑补偿）
    private(set) var tableSurfaceNormal: SIMD3<Float> = SIMD3<Float>(0, 1, 0)

    /// 桌面中心附近允许的最大放置/作战半径（米 — 扩展为大型月球科幻战场，可配合 HUD 缩放自由适配桌面/客厅地板）
    static let battlefieldRadius: Float = 0.88
    static let maxPlacementRadius: Float = 1.15

    /// 当玩家在扫描模式下重新校准桌面锚点时，回调通知 CombatManager 迁移已有战场实体
    var onTableAnchorRelocated: ((_ oldAnchor: AnchorEntity, _ newAnchor: AnchorEntity) -> Void)?

    init(arView: ARView, gameState: GameState) {
        self.arView = arView
        self.gameState = gameState
        super.init()
        arView.session.delegate = self
    }

    // MARK: - 会话生命周期

    /// 启动或重启支持 LiDAR 的 AR 会话
    func startSession(resetTracking: Bool = true) {
        guard let arView = arView else { return }

        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal]
        config.environmentTexturing = .automatic

        // 优先启用带语义分类的 LiDAR 网格重建（iPhone 12 Pro 及以上 Pro 系列）
        let supportsClassified = ARWorldTrackingConfiguration.supportsSceneReconstruction(.meshWithClassification)
        let supportsMesh = ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh)

        if supportsClassified {
            config.sceneReconstruction = .meshWithClassification
            gameState?.lidarSupported = true
        } else if supportsMesh {
            config.sceneReconstruction = .mesh
            gameState?.lidarSupported = true
        } else {
            // 非 Pro 设备自动降级为纯水平平面检测，配合安全防穿透碰撞底板仍可完整游玩
            gameState?.lidarSupported = false
            gameState?.statusMessage = "当前设备无 LiDAR 扫描仪，已自动启用水平面检测 + 物理碰撞底板"
        }

        // 启用真实环境遮挡、真实物理碰撞与环境光照接收
        arView.environment.sceneUnderstanding.options.insert([
            .occlusion,
            .physics,
            .receivesLighting
        ])

        // 启用深度人像/手部遮挡（伸手挡在虚拟建筑前方时可正确遮挡）
        if ARWorldTrackingConfiguration.supportsFrameSemantics(.personSegmentationWithDepth) {
            config.frameSemantics.insert(.personSegmentationWithDepth)
        } else if ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth) {
            config.frameSemantics.insert(.sceneDepth)
        }

        if resetTracking {
            meshAnchorIDs.removeAll()
            planeAnchorIDs.removeAll()
            if let existing = tableAnchor {
                arView.scene.removeAnchor(existing)
                tableAnchor = nil
            }
            gameState?.hasTableAnchor = false
            gameState?.meshAnchorCount = 0
            gameState?.planeAnchorCount = 0
            gameState?.detectedTableTiltDegrees = 0
            gameState?.isReticleHittingSurface = false
        }

        setupScanReticleIfNeeded(in: arView)
        setMeshOverlayVisible(gameState?.showLiDARMeshOverlay ?? true)

        let options: ARSession.RunOptions = resetTracking ? [.resetTracking, .removeExistingAnchors] : []
        arView.session.run(config, options: options)
    }

    /// 暂停 AR 会话
    func pauseSession() {
        arView?.session.pause()
    }

    /// 切换 LiDAR 场景理解网格线框显示
    func setMeshOverlayVisible(_ visible: Bool) {
        guard let arView = arView else { return }
        if visible {
            arView.debugOptions.insert(.showSceneUnderstanding)
        } else {
            arView.debugOptions.remove(.showSceneUnderstanding)
        }
    }

    /// 控制战场战术边界环与扫描准星的显隐（3D 月球岩石沙盘全程保持显示）
    func updateVisualGuides(for mode: GameMode) {
        scanReticleAnchor?.isEnabled = (mode == .scan)
        arenaGuideEntity?.isEnabled = (mode != .attack)
        lunarDioramaEntity?.isEnabled = true
    }

    // MARK: - 实时桌面扫描准星与倾角探测

    /// 每帧在扫描模式下更新 3D 桌面准星位置及实时倾角读数
    func updateScanReticle(isScanMode: Bool) {
        guard let arView = arView, let reticle = scanReticleAnchor else { return }

        guard isScanMode else {
            reticle.isEnabled = false
            return
        }

        let center = CGPoint(x: arView.bounds.midX, y: arView.bounds.midY)
        guard center.x > 0, center.y > 0 else { return }

        if let hit = performHorizontalRaycast(from: center) {
            reticle.isEnabled = true
            reticle.transform = Transform(matrix: hit.worldTransform)

            let normal = extractUpwardNormal(from: hit.worldTransform)
            let tiltDegrees = computeTiltDegrees(from: normal)
            gameState?.detectedTableTiltDegrees = tiltDegrees
            gameState?.isReticleHittingSurface = true

            // 命中可锚定平面时准星高亮为翡翠绿（仅状态变化时更新材质，避免每帧重复分配）
            if !isReticleHighlighted {
                isReticleHighlighted = true
                updateReticleMaterial(reticleReadyMaterial)
            }
        } else {
            reticle.isEnabled = false
            gameState?.isReticleHittingSurface = false
            if isReticleHighlighted {
                isReticleHighlighted = false
                updateReticleMaterial(reticleSearchingMaterial)
            }
        }
    }

    // MARK: - 桌面主锚点锁定与射线检测

    /// 通过屏幕中心射线检测锁定桌面主锚点
    @discardableResult
    func lockTableAnchorAtScreenCenter() -> AnchorEntity? {
        guard let arView = arView else { return nil }
        let center = CGPoint(x: arView.bounds.midX, y: arView.bounds.midY)
        return lockTableAnchor(at: center)
    }

    /// 在指定屏幕点执行多级水平面/LiDAR 射线检测并锁定或重校准桌面主锚点
    @discardableResult
    func lockTableAnchor(at point: CGPoint) -> AnchorEntity? {
        guard let arView = arView else { return nil }

        guard let hit = performHorizontalRaycast(from: point) else {
            HapticManager.shared.warning()
            gameState?.statusMessage = "未检测到稳定水平桌面，请保持 40~90cm 距离缓慢移动镜头"
            return nil
        }

        // 提取桌面真实法向量并计算桌面倾角（用于反重力 PID 防滑与竖直悬浮补偿）
        let surfaceNormal = extractUpwardNormal(from: hit.worldTransform)
        tableSurfaceNormal = surfaceNormal
        let tiltDeg = computeTiltDegrees(from: surfaceNormal)

        // 将主锚点沿桌面法线抬升 dioramaDeckThickness（2.8cm），使 3D 厚体月岩沙盘底面正好严丝合缝压在真实桌面上，
        // 既不被 LiDAR 桌面遮挡裁切，又让 local y = 0 严格对应沙盘平坦作战台面！
        var elevatedTransform = hit.worldTransform
        elevatedTransform.columns.3.x += surfaceNormal.x * Self.dioramaDeckThickness
        elevatedTransform.columns.3.y += surfaceNormal.y * Self.dioramaDeckThickness
        elevatedTransform.columns.3.z += surfaceNormal.z * Self.dioramaDeckThickness

        let newAnchor = AnchorEntity(world: elevatedTransform)
        newAnchor.name = "TabletopBattlefieldAnchor"

        // 安装防穿透透明物理底板 + 3D 雕刻月岩沙盘 + 实时定向阳光阴影 + 战术边界环
        installDeskSafetyCollider(on: newAnchor)
        installDioramaLighting(on: newAnchor)
        let visuals = installLunarDioramaAndGuides(on: newAnchor)
        lunarDioramaEntity = visuals.diorama
        arenaGuideEntity = visuals.guideRing
        arView.scene.addAnchor(newAnchor)

        // 若此前已锁定过桌面，将已有建筑与士兵平滑迁移至新锚点，避免孤儿实体残留
        if let oldAnchor = tableAnchor {
            onTableAnchorRelocated?(oldAnchor, newAnchor)
            arView.scene.removeAnchor(oldAnchor)
        }

        tableAnchor = newAnchor
        HapticManager.shared.success()

        gameState?.hasTableAnchor = true
        gameState?.detectedTableTiltDegrees = tiltDeg
        if tiltDeg >= 2.0 {
            gameState?.statusMessage = String(format: "桌面已锁定（检测到 %.1f° 倾角，反重力 PID 将自动保持建筑竖直）", tiltDeg)
        } else {
            gameState?.statusMessage = "桌面锚点已锁定！切换至「防御部署」放置建筑或一键部署堡垒"
        }

        return newAnchor
    }

    // MARK: - 双人近场共享真实桌面（ARWorldMap 导出与重定位）

    /// 房主导出当前 LiDAR 空间地图与桌面主锚点矩阵，用于发送给同桌同伴共享同一张真实桌面
    func captureSharedWorldMap(completion: @escaping @MainActor (Data?, [Float]?) -> Void) {
        guard let arView = arView, let anchor = tableAnchor else {
            completion(nil, nil)
            return
        }
        let worldMatrix = anchor.transformMatrix(relativeTo: nil)
        let flatMatrix = Self.flattenMatrix(worldMatrix)
        arView.session.getCurrentWorldMap { worldMap, _ in
            let encoded: Data?
            if let map = worldMap {
                encoded = try? NSKeyedArchiver.archivedData(withRootObject: map, requiringSecureCoding: true)
            } else {
                encoded = nil
            }
            Task { @MainActor in
                completion(encoded, flatMatrix)
            }
        }
    }

    /// 同伴接收房主发来的 ARWorldMap 并自动安装同一真实空间坐标的桌面主锚点
    func applySharedWorldMap(_ mapData: Data, anchorMatrix: [Float]) {
        guard let arView = arView,
              anchorMatrix.count == 16,
              let worldMap = try? NSKeyedUnarchiver.unarchivedObject(ofClass: ARWorldMap.self, from: mapData) else {
            gameState?.statusMessage = "空间地图解析失败，请各自点击「锁定当前桌面」同样可实时联机对战"
            return
        }

        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal]
        config.environmentTexturing = .automatic
        config.initialWorldMap = worldMap
        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.meshWithClassification) {
            config.sceneReconstruction = .meshWithClassification
        } else if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
            config.sceneReconstruction = .mesh
        }
        if ARWorldTrackingConfiguration.supportsFrameSemantics(.personSegmentationWithDepth) {
            config.frameSemantics.insert(.personSegmentationWithDepth)
        }
        arView.session.run(config, options: [.resetTracking, .removeExistingAnchors])

        let transform = Self.unflattenMatrix(anchorMatrix)
        let sharedAnchor = AnchorEntity(world: transform)
        sharedAnchor.name = "TabletopBattlefieldAnchor"
        tableSurfaceNormal = extractUpwardNormal(from: transform)
        installDeskSafetyCollider(on: sharedAnchor)
        installDioramaLighting(on: sharedAnchor)
        let visuals = installLunarDioramaAndGuides(on: sharedAnchor)
        lunarDioramaEntity = visuals.diorama
        arenaGuideEntity = visuals.guideRing
        arView.scene.addAnchor(sharedAnchor)

        if let oldAnchor = tableAnchor {
            onTableAnchorRelocated?(oldAnchor, sharedAnchor)
            arView.scene.removeAnchor(oldAnchor)
        }
        tableAnchor = sharedAnchor
        gameState?.hasTableAnchor = true
        gameState?.sharedWorldMapSynced = true
        gameState?.statusMessage = "已接收房主共享桌面地图！请将镜头对准同一张桌面完成对齐"
        HapticManager.shared.success()
    }

    private static func flattenMatrix(_ m: simd_float4x4) -> [Float] {
        [
            m.columns.0.x, m.columns.0.y, m.columns.0.z, m.columns.0.w,
            m.columns.1.x, m.columns.1.y, m.columns.1.z, m.columns.1.w,
            m.columns.2.x, m.columns.2.y, m.columns.2.z, m.columns.2.w,
            m.columns.3.x, m.columns.3.y, m.columns.3.z, m.columns.3.w
        ]
    }

    private static func unflattenMatrix(_ a: [Float]) -> simd_float4x4 {
        simd_float4x4(
            SIMD4<Float>(a[0], a[1], a[2], a[3]),
            SIMD4<Float>(a[4], a[5], a[6], a[7]),
            SIMD4<Float>(a[8], a[9], a[10], a[11]),
            SIMD4<Float>(a[12], a[13], a[14], a[15])
        )
    }

    /// 将屏幕点击点转换为 tableAnchor 局部坐标系中的放置位置
    /// 优先命中 LiDAR/真实平面（支持把建筑直接摆在桌面的书本/杯垫上），边缘处平滑回退到数学平面求交。
    func raycastDeskLocalPosition(from screenPoint: CGPoint) -> SIMD3<Float>? {
        guard let arView = arView, let tableAnchor = tableAnchor else { return nil }

        // 1. 优先尝试 ARKit 真实水平面 / LiDAR 估计平面
        if let hit = performHorizontalRaycast(from: screenPoint) {
            let worldPos = SIMD3<Float>(
                hit.worldTransform.columns.3.x,
                hit.worldTransform.columns.3.y,
                hit.worldTransform.columns.3.z
            )
            var localPos = tableAnchor.convert(position: worldPos, from: nil)
            let horizontalRadius = simd_length(SIMD2<Float>(localPos.x, localPos.z))

            if horizontalRadius <= Self.maxPlacementRadius {
                // 命中真实桌面时 localPos.y 约为 -0.028，自动贴齐月岩沙盘表面 y=0；若命中高于沙盘的桌面书本则保留高差
                if localPos.y < 0.015 || localPos.y > 0.14 {
                    localPos.y = 0
                }
                return localPos
            }
        }

        // 2. 回退方案：使用屏幕射线与已锁定桌面平面的数学求交，显著提升边缘点击成功率
        guard let worldHit = intersectRayWithLockedTablePlane(from: screenPoint) else {
            return nil
        }
        let localPos = tableAnchor.convert(position: worldHit, from: nil)
        let horizontalRadius = simd_length(SIMD2<Float>(localPos.x, localPos.z))
        guard horizontalRadius <= Self.maxPlacementRadius else { return nil }

        return SIMD3<Float>(localPos.x, 0, localPos.z)
    }

    /// 在进攻模式下将屏幕点击点（或中心准星）转换为世界空间瞄准目标点
    func raycastWorldTarget(from screenPoint: CGPoint) -> SIMD3<Float>? {
        guard let arView = arView else { return nil }

        // 先尝试命中场景内已有的 3D 建筑实体，实现指哪打哪
        if let entityHit = arView.hitTest(screenPoint, query: .nearest, mask: GameCollisionGroup.building).first {
            return entityHit.position
        }

        // 其次命中真实桌面 / LiDAR 网格
        if let planeHit = performHorizontalRaycast(from: screenPoint) {
            return SIMD3<Float>(
                planeHit.worldTransform.columns.3.x,
                planeHit.worldTransform.columns.3.y,
                planeHit.worldTransform.columns.3.z
            )
        }

        // 最后回退至锁定桌面数学平面求交
        return intersectRayWithLockedTablePlane(from: screenPoint)
    }

    // MARK: - 私有辅助：射线检测与基础设施构建

    /// 分级水平射线检测：优先精确平面几何，再回退 LiDAR 估算表面
    private func performHorizontalRaycast(from point: CGPoint) -> ARRaycastResult? {
        guard let arView = arView else { return nil }

        if let exactHit = arView.raycast(from: point, allowing: .existingPlaneGeometry, alignment: .horizontal).first {
            return exactHit
        }
        if let estimatedHit = arView.raycast(from: point, allowing: .estimatedPlane, alignment: .horizontal).first {
            return estimatedHit
        }
        return nil
    }

    /// 射线与已锁定桌面无限平面的数学求交
    private func intersectRayWithLockedTablePlane(from screenPoint: CGPoint) -> SIMD3<Float>? {
        guard let arView = arView,
              let tableAnchor = tableAnchor,
              let ray = arView.ray(through: screenPoint) else {
            return nil
        }

        let planeOrigin = tableAnchor.position(relativeTo: nil)
        let planeNormal = simd_normalize(tableSurfaceNormal)
        let denom = simd_dot(ray.direction, planeNormal)

        // 射线与桌面几乎平行或背离桌面时忽略
        guard abs(denom) > 0.001 else { return nil }
        let t = simd_dot(planeOrigin - ray.origin, planeNormal) / denom
        guard t > 0.08 && t < 3.5 else { return nil }

        return ray.origin + ray.direction * t
    }

    private func extractUpwardNormal(from transform: simd_float4x4) -> SIMD3<Float> {
        let upCol = transform.columns.1
        var normal = simd_normalize(SIMD3<Float>(upCol.x, upCol.y, upCol.z))
        if normal.y < 0 {
            normal = -normal
        }
        return normal
    }

    private func computeTiltDegrees(from normal: SIMD3<Float>) -> Float {
        let dotVal = max(-1.0, min(1.0, simd_dot(simd_normalize(normal), SIMD3<Float>(0, 1, 0))))
        return acos(dotVal) * (180.0 / .pi)
    }

    /// 在 tableAnchor 下表面挂载不可见静态防穿透底板（适配扩大后的大型月球科幻战场）
    private func installDeskSafetyCollider(on anchor: AnchorEntity) {
        let floorThickness: Float = 0.02
        let floorExtent: Float = 3.2
        let floorShape = ShapeResource.generateBox(size: SIMD3<Float>(floorExtent, floorThickness, floorExtent))

        let floorEntity = Entity()
        floorEntity.name = "DeskSafetyCollider"
        // 顶面严格齐平于 local y = 0（真实桌面表面）
        floorEntity.position = SIMD3<Float>(0, -floorThickness * 0.5, 0)
        floorEntity.components.set(CollisionComponent(
            shapes: [floorShape],
            filter: CollisionFilter(group: GameCollisionGroup.desk, mask: .all)
        ))
        floorEntity.components.set(PhysicsBodyComponent(
            shapes: [floorShape],
            mass: 10.0,
            material: .generate(staticFriction: 0.85, dynamicFriction: 0.68, restitution: 0.12),
            mode: .static
        ))

        anchor.addChild(floorEntity)
    }

    /// 为 3D 月岩沙盘安装电影级斜射主阳光（开启 iOS 18 实时软阴影）与冷蓝天空补光，让炮塔/机甲/陨石坑投出立体阴影
    private func installDioramaLighting(on anchor: AnchorEntity) {
        let sunLight = DirectionalLight()
        sunLight.name = "DioramaKeySunlight"
        sunLight.light.color = UIColor(red: 1.0, green: 0.96, blue: 0.90, alpha: 1.0)
        sunLight.light.intensity = 1850
        var shadowConfig = DirectionalLightComponent.Shadow()
        shadowConfig.shadowProjection = .automatic(maximumDistance: 3.4)
        shadowConfig.depthBias = 1.5
        sunLight.shadow = shadowConfig
        anchor.addChild(sunLight)
        sunLight.look(at: .zero, from: SIMD3<Float>(0.92, 1.38, 0.86), relativeTo: anchor)

        // 对侧冷蓝科技环境补光，防止暗面死黑并增强金属装甲边缘反光
        let fillNode = Entity()
        fillNode.name = "DioramaRimFillLight"
        fillNode.position = SIMD3<Float>(-0.95, 0.88, -0.82)
        fillNode.components.set(PointLightComponent(
            color: UIColor(red: 0.62, green: 0.82, blue: 1.0, alpha: 1.0),
            intensity: 520,
            attenuationRadius: 2.8
        ))
        anchor.addChild(fillNode)
    }

    /// 构建 3D 雕刻厚体不规则月岩沙盘（Models/lunar_diorama.usdz）+ 8 座月球边界信标塔 + 战术部署引导环
    private func installLunarDioramaAndGuides(on anchor: AnchorEntity) -> (diorama: Entity, guideRing: Entity) {
        let dioramaRoot = Entity()
        dioramaRoot.name = "LunarRockDioramaRoot"

        let r = Self.battlefieldRadius

        // 1. 优先加载 Blender 4.4 雕刻的 3D 厚体不规则月岩战术沙盘（含深陨石坑、锯齿岩壁、28块玄武岩巨石与 2K PBR 贴图）
        if let sculptedSlab = BuildingFactory.loadRawUSDZ(named: "lunar_diorama") {
            sculptedSlab.position = .zero
            dioramaRoot.addChild(sculptedSlab)
        } else {
            // 极端兜底：无 .usdz 时退回程序化月球圆盘
            let lunarDisc = ModelEntity(
                mesh: .generateCylinder(height: 0.0025, radius: r * 1.12),
                materials: [TacticalMaterialLibrary.shared.lunarSurfaceMaterial()]
            )
            lunarDisc.position = SIMD3<Float>(0, 0.0012, 0)
            dioramaRoot.addChild(lunarDisc)
        }

        // 2. 沿不规则月岩沙盘外缘稳固安放 8 座高精度月球战术信标塔（全程常亮，构建科幻基地边界氛围）
        let cyanMat = UnlitMaterial(color: UIColor.systemCyan.withAlphaComponent(0.82))
        let pylonMat = TacticalMaterialLibrary.shared.darkSteelMaterial()
        for i in 0..<8 {
            let a = (Float(i) / 8.0) * 2 * .pi + .pi / 8.0
            let bx = cos(a) * 0.82
            let bz = sin(a) * 0.70
            if let beaconModel = BuildingFactory.loadCustomUSDZ(named: "lunar_beacon", targetHeight: 0.092, yawOffset: -a + .pi / 2) {
                beaconModel.position = SIMD3<Float>(bx, 0.008, bz)
                dioramaRoot.addChild(beaconModel)
            } else {
                let pylon = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.014, 0.044, 0.014), cornerRadius: 0.002), materials: [pylonMat])
                pylon.position = SIMD3<Float>(bx, 0.024, bz)
                let strip = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.005, 0.028, 0.016)), materials: [cyanMat])
                strip.position = SIMD3<Float>(0, 0.004, 0)
                pylon.addChild(strip)
                dioramaRoot.addChild(pylon)
            }
        }

        // 3. 防御部署阶段全息虚线警戒环（进入进攻阶段自动隐藏，保持真实月岩沙盘沉浸感）
        let guideRing = Entity()
        guideRing.name = "ArenaDeploymentGuideRing"
        let ringSegs = 40
        let ringRx: Float = 0.76
        let ringRz: Float = 0.64
        for i in 0..<ringSegs {
            let a = (Float(i) / Float(ringSegs)) * 2 * .pi
            let seg = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.052, 0.0022, 0.0042)), materials: [cyanMat])
            seg.position = SIMD3<Float>(cos(a) * ringRx, 0.004, sin(a) * ringRz)
            seg.orientation = simd_quatf(angle: -a + .pi / 2, axis: SIMD3<Float>(0, 1, 0))
            guideRing.addChild(seg)
        }

        anchor.addChild(dioramaRoot)
        anchor.addChild(guideRing)
        return (dioramaRoot, guideRing)
    }

    /// 构建扫描模式 3D 表面贴合准星（使用 iOS 17 原生 Box 组合，零外部资源依赖）
    private func setupScanReticleIfNeeded(in arView: ARView) {
        if let existing = scanReticleAnchor {
            arView.scene.removeAnchor(existing)
        }
        scanReticleBars.removeAll()

        let reticleAnchor = AnchorEntity(world: .zero)
        reticleAnchor.name = "ScanSurfaceReticle"
        reticleAnchor.isEnabled = false

        let mat = UnlitMaterial(color: UIColor.systemCyan.withAlphaComponent(0.85))
        let half: Float = 0.065
        let segLen: Float = 0.042
        let thickness: Float = 0.0045
        let height: Float = 0.002

        let specs: [(SIMD3<Float>, SIMD3<Float>)] = [
            (SIMD3<Float>(segLen, height, thickness), SIMD3<Float>(0, height * 0.5, -half)),
            (SIMD3<Float>(segLen, height, thickness), SIMD3<Float>(0, height * 0.5, half)),
            (SIMD3<Float>(thickness, height, segLen), SIMD3<Float>(-half, height * 0.5, 0)),
            (SIMD3<Float>(thickness, height, segLen), SIMD3<Float>(half, height * 0.5, 0)),
            (SIMD3<Float>(0.012, height, 0.012), SIMD3<Float>(0, height * 0.5, 0))
        ]

        for (size, pos) in specs {
            let bar = ModelEntity(mesh: .generateBox(size: size), materials: [mat])
            bar.position = pos
            reticleAnchor.addChild(bar)
            scanReticleBars.append(bar)
        }

        arView.scene.addAnchor(reticleAnchor)
        scanReticleAnchor = reticleAnchor
    }

    private func updateReticleMaterial(_ material: UnlitMaterial) {
        for bar in scanReticleBars {
            bar.model?.materials = [material]
        }
    }

    // MARK: - ARSessionDelegate 线程安全回调（nonisolated 桥接至 MainActor）

    nonisolated func session(_ session: ARSession, didAdd anchors: [ARAnchor]) {
        let addedMeshes = anchors.compactMap { ($0 as? ARMeshAnchor)?.identifier }
        let addedPlanes = anchors.compactMap { ($0 as? ARPlaneAnchor)?.identifier }
        guard !addedMeshes.isEmpty || !addedPlanes.isEmpty else { return }

        Task { @MainActor [weak self] in
            guard let self = self else { return }
            self.meshAnchorIDs.formUnion(addedMeshes)
            self.planeAnchorIDs.formUnion(addedPlanes)
            self.gameState?.meshAnchorCount = self.meshAnchorIDs.count
            self.gameState?.planeAnchorCount = self.planeAnchorIDs.count
        }
    }

    nonisolated func session(_ session: ARSession, didUpdate anchors: [ARAnchor]) {
        let updatedMeshes = anchors.compactMap { ($0 as? ARMeshAnchor)?.identifier }
        let updatedPlanes = anchors.compactMap { ($0 as? ARPlaneAnchor)?.identifier }
        guard !updatedMeshes.isEmpty || !updatedPlanes.isEmpty else { return }

        Task { @MainActor [weak self] in
            guard let self = self else { return }
            let oldMeshCount = self.meshAnchorIDs.count
            let oldPlaneCount = self.planeAnchorIDs.count
            self.meshAnchorIDs.formUnion(updatedMeshes)
            self.planeAnchorIDs.formUnion(updatedPlanes)
            if self.meshAnchorIDs.count != oldMeshCount {
                self.gameState?.meshAnchorCount = self.meshAnchorIDs.count
            }
            if self.planeAnchorIDs.count != oldPlaneCount {
                self.gameState?.planeAnchorCount = self.planeAnchorIDs.count
            }
        }
    }

    nonisolated func session(_ session: ARSession, didRemove anchors: [ARAnchor]) {
        let removedMeshes = anchors.compactMap { ($0 as? ARMeshAnchor)?.identifier }
        let removedPlanes = anchors.compactMap { ($0 as? ARPlaneAnchor)?.identifier }
        guard !removedMeshes.isEmpty || !removedPlanes.isEmpty else { return }

        Task { @MainActor [weak self] in
            guard let self = self else { return }
            self.meshAnchorIDs.subtract(removedMeshes)
            self.planeAnchorIDs.subtract(removedPlanes)
            self.gameState?.meshAnchorCount = self.meshAnchorIDs.count
            self.gameState?.planeAnchorCount = self.planeAnchorIDs.count
        }
    }

    nonisolated func session(_ session: ARSession, cameraDidChangeTrackingState camera: ARCamera) {
        let description: String
        switch camera.trackingState {
        case .normal:
            description = "AR 追踪稳定"
        case .notAvailable:
            description = "AR 追踪不可用"
        case .limited(let reason):
            switch reason {
            case .initializing:
                description = "正在初始化空间定位..."
            case .excessiveMotion:
                description = "移动过快，请放慢手持速度"
            case .insufficientFeatures:
                description = "桌面纹理较少或光线偏暗，请补光并扫视桌面边缘"
            case .relocalizing:
                description = "正在重新定位真实空间..."
            @unknown default:
                description = "AR 追踪受限"
            }
        }

        Task { @MainActor [weak self] in
            self?.gameState?.trackingQualityText = description
        }
    }

    nonisolated func session(_ session: ARSession, didFailWithError error: Error) {
        let errorText = error.localizedDescription
        Task { @MainActor [weak self] in
            self?.gameState?.statusMessage = "AR 会话异常：\(errorText)"
            self?.gameState?.trackingQualityText = "会话中断"
        }
    }

    nonisolated func sessionWasInterrupted(_ session: ARSession) {
        Task { @MainActor [weak self] in
            self?.gameState?.statusMessage = "AR 追踪已中断，返回前景后请重新对准桌面"
            self?.gameState?.trackingQualityText = "追踪暂停"
        }
    }

    nonisolated func sessionInterruptionEnded(_ session: ARSession) {
        Task { @MainActor [weak self] in
            self?.gameState?.statusMessage = "AR 追踪已恢复，可继续桌面攻防"
            self?.gameState?.trackingQualityText = "AR 追踪稳定"
        }
    }
}
