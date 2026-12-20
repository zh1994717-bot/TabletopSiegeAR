import SwiftUI
import RealityKit
import ARKit
import Combine

/// SwiftUI 与 RealityKit ARView 的桥接容器
/// 通过 @MainActor Coordinator 统一协调 ARSessionManager、CombatManager、AntiGravityHelper，
/// 以及手机端点击手势（扫描锁定 / 防御放置 / 进攻精确炮击）与 HUD 指令总线。
struct ARViewContainer: UIViewRepresentable {
    @EnvironmentObject private var gameState: GameState

    func makeCoordinator() -> Coordinator {
        Coordinator(gameState: gameState)
    }

    func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero)
        arView.automaticallyConfigureSession = false

        // 绑定全屏点击手势（不同模式下自动映射为锁定桌面 / 放置建筑 / 精确炮击）
        let tapGesture = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleTap(_:))
        )
        arView.addGestureRecognizer(tapGesture)

        context.coordinator.setup(with: arView)
        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {
        context.coordinator.syncConfiguration()
    }

    static func dismantleUIView(_ uiView: ARView, coordinator: Coordinator) {
        coordinator.teardown()
    }

    // MARK: - 协调器

    @MainActor
    final class Coordinator: NSObject {
        private let gameState: GameState
        private let antiGravityHelper = AntiGravityHelper()

        private var arSessionManager: ARSessionManager?
        private var combatManager: CombatManager?
        private var multiplayerManager: MultiplayerManager?
        private var cancellables: Set<AnyCancellable> = []

        init(gameState: GameState) {
            self.gameState = gameState
            super.init()
        }

        func setup(with arView: ARView) {
            let sessionManager = ARSessionManager(arView: arView, gameState: gameState)
            let combat = CombatManager(arView: arView, gameState: gameState, antiGravityHelper: antiGravityHelper)
            let mp = MultiplayerManager(gameState: gameState)

            // 桌面重校准时无缝迁移已有战场实体
            sessionManager.onTableAnchorRelocated = { [weak combat] oldAnchor, newAnchor in
                combat?.relocateEntities(from: oldAnchor, to: newAnchor)
            }

            // 向战斗管理器注入实时桌面法向量、主锚点与准星射线查询
            combat.tableSurfaceNormalProvider = { [weak sessionManager] in
                sessionManager?.tableSurfaceNormal ?? SIMD3<Float>(0, 1, 0)
            }
            combat.tableAnchorProvider = { [weak sessionManager] in
                sessionManager?.tableAnchor
            }
            combat.screenCenterAimProvider = { [weak sessionManager, weak arView] in
                guard let arView = arView else { return nil }
                let center = CGPoint(x: arView.bounds.midX, y: arView.bounds.midY)
                return sessionManager?.raycastWorldTarget(from: center)
            }
            combat.onFrameTick = { [weak sessionManager, weak gameState] in
                guard let gameState = gameState else { return }
                sessionManager?.updateScanReticle(isScanMode: gameState.mode == .scan)
            }

            // 绑定本地攻防操作 -> 自动广播给近场联机同伴
            combat.onLocalBuildingPlaced = { [weak mp] kind, localPos, isEmergency in
                mp?.send(.placeBuilding(kind: kind, x: localPos.x, y: localPos.y, z: localPos.z, isEmergency: isEmergency))
            }
            combat.onLocalUndoBuilding = { [weak mp] in
                mp?.send(.undoBuilding)
            }
            combat.onLocalPresetFortress = { [weak mp] in
                mp?.send(.presetFortress)
            }
            combat.onLocalBattleStarted = { [weak mp] infinite in
                mp?.send(.startBattle(infinite: infinite))
            }
            combat.onLocalUnitsDeployed = { [weak mp] kind, positions in
                let encoded = positions.map { [$0.x, $0.y, $0.z] }
                mp?.send(.deployUnits(kind: kind, positions: encoded))
            }
            combat.onLocalCannonFired = { [weak mp] localStart, localVel in
                mp?.send(.fireCannon(
                    localStart: [localStart.x, localStart.y, localStart.z],
                    localVelocity: [localVel.x, localVel.y, localVel.z]
                ))
            }
            combat.onLocalRematch = { [weak mp] swapRoles in
                mp?.send(.rematch(swapRoles: swapRoles))
            }
            combat.onLocalResetBattlefield = { [weak mp] in
                mp?.send(.clearBattlefield)
            }

            // 收到远端联机数据包 -> 在本地桌面实时同步重放
            mp.onReceivePacket = { [weak self] packet in
                self?.handleMultiplayerPacket(packet)
            }

            // 同伴连入房主时自动同步共享桌面地图与反重力参数
            mp.onPeerConnectedAsHost = { [weak self] in
                self?.syncSharedWorldMapToPeer()
            }

            self.arSessionManager = sessionManager
            self.combatManager = combat
            self.multiplayerManager = mp

            syncConfiguration()
            sessionManager.startSession(resetTracking: true)
            bindHUDCommands()
        }

        /// 将 SwiftUI HUD 状态与全部反重力 PID 参数同步至底层引擎
        func syncConfiguration() {
            arSessionManager?.setMeshOverlayVisible(gameState.showLiDARMeshOverlay)
            arSessionManager?.updateVisualGuides(for: gameState.mode)

            antiGravityHelper.config.isEnabled = gameState.antiGravityEnabled
            antiGravityHelper.config.structureGravityCompensation = gameState.gravityCompensationRatio
            antiGravityHelper.config.hoverAltitude = gameState.hoverAltitude
            antiGravityHelper.config.uprightKp = gameState.uprightKp
            antiGravityHelper.config.uprightKi = gameState.uprightKi
            antiGravityHelper.config.uprightKd = gameState.uprightKd
            antiGravityHelper.config.ballisticLiftRatio = gameState.ballisticLiftRatio
            antiGravityHelper.config.debrisSlowFallDamping = gameState.debrisSlowFallDamping
            antiGravityHelper.config.simulatedTiltDegrees = gameState.simulatedTiltDegrees
        }

        func teardown() {
            cancellables.removeAll()
            multiplayerManager?.teardown()
            combatManager?.teardown()
            arSessionManager?.pauseSession()
        }

        private func syncSharedWorldMapToPeer() {
            guard let sessionManager = arSessionManager, let mp = multiplayerManager else { return }
            guard sessionManager.tableAnchor != nil else {
                gameState.statusMessage = "请先在「扫描锁定」下锁定桌面，再点击同步共享真实桌面"
                return
            }
            gameState.statusMessage = "正在打包 LiDAR 桌面空间地图发送给同伴..."
            sessionManager.captureSharedWorldMap { [weak self, weak mp] mapData, matrix in
                guard let self = self else { return }
                if let data = mapData, let mat = matrix {
                    mp?.send(.sharedWorldMap(mapData: data, anchorMatrix: mat))
                    self.gameState.sharedWorldMapSynced = true
                    self.gameState.statusMessage = "已将真实桌面 ARWorldMap 同步给同伴！"
                    HapticManager.shared.success()
                } else {
                    self.gameState.statusMessage = "空间特征尚未充分积累，请稍微扫视桌面边缘再点同步（也可各自锁定桌面直接开战）"
                }
            }
        }

        private func handleMultiplayerPacket(_ packet: MultiplayerPacket) {
            switch packet {
            case .roleSync:
                break

            case .sharedWorldMap(let mapData, let anchorMatrix):
                arSessionManager?.applySharedWorldMap(mapData, anchorMatrix: anchorMatrix)

            case .placeBuilding(let kind, let x, let y, let z, _):
                guard let anchor = arSessionManager?.tableAnchor else { return }
                let rec = BuildingFactory.createBuilding(kind: kind, at: SIMD3<Float>(x, y, z))
                combatManager?.registerBuilding(rec, parentAnchor: anchor, skipSpacingCheck: false, fromRemote: true)

            case .undoBuilding:
                combatManager?.undoLastBuilding(fromRemote: true)

            case .presetFortress:
                guard let anchor = arSessionManager?.tableAnchor else { return }
                combatManager?.deployPresetFortress(on: anchor, fromRemote: true)

            case .clearBattlefield:
                combatManager?.resetAll(fromRemote: true)
                gameState.statusMessage = "同伴清空了战场，准备重新布防"

            case .startBattle(let infinite):
                gameState.infiniteAmmoSandbox = infinite
                combatManager?.beginBattleIfReady(fromRemote: true)
                gameState.mode = (gameState.playerRole == .defender) ? .defend : .attack
                gameState.showLiDARMeshOverlay = false
                gameState.statusMessage = "【联机开战】双人桌面攻防战正式打响！"
                HapticManager.shared.success()

            case .deployUnits(let kind, let positions):
                guard let anchor = arSessionManager?.tableAnchor else { return }
                let vecs = positions.compactMap { arr -> SIMD3<Float>? in
                    guard arr.count >= 3 else { return nil }
                    return SIMD3<Float>(arr[0], arr[1], arr[2])
                }
                combatManager?.deployUnitsFromRemote(kind: kind, positions: vecs, on: anchor)

            case .fireCannon(let startArr, let velArr):
                guard let anchor = arSessionManager?.tableAnchor,
                      startArr.count >= 3, velArr.count >= 3 else { return }
                let s = SIMD3<Float>(startArr[0], startArr[1], startArr[2])
                let v = SIMD3<Float>(velArr[0], velArr[1], velArr[2])
                combatManager?.fireCannonFromRemote(localStart: s, localVelocity: v, on: anchor)

            case .antiGravitySync(let enabled, let comp, let hover, let lift, let damp, let kp, let ki, let kd, let simTilt):
                gameState.antiGravityEnabled = enabled
                gameState.gravityCompensationRatio = comp
                gameState.hoverAltitude = hover
                gameState.ballisticLiftRatio = lift
                gameState.debrisSlowFallDamping = damp
                gameState.uprightKp = kp
                gameState.uprightKi = ki
                gameState.uprightKd = kd
                gameState.simulatedTiltDegrees = simTilt
                syncConfiguration()

            case .rematch(let swapRoles):
                guard let anchor = arSessionManager?.tableAnchor else { return }
                if swapRoles {
                    gameState.playerRole = gameState.playerRole.opposite
                    gameState.peerRole = gameState.playerRole.opposite
                }
                combatManager?.rematchCurrentFortress(on: anchor, swapRoles: swapRoles, fromRemote: true)
            }
        }

        /// 订阅 HUD 动作总线
        private func bindHUDCommands() {
            gameState.lockDeskAnchorSubject
                .receive(on: DispatchQueue.main)
                .sink { [weak self] in
                    MainActor.assumeIsolated {
                        self?.arSessionManager?.lockTableAnchorAtScreenCenter()
                    }
                }
                .store(in: &cancellables)

            gameState.restartARSessionSubject
                .receive(on: DispatchQueue.main)
                .sink { [weak self] in
                    MainActor.assumeIsolated {
                        guard let self = self else { return }
                        self.combatManager?.resetAll()
                        self.arSessionManager?.startSession(resetTracking: true)
                        self.gameState.mode = .scan
                        self.gameState.showLiDARMeshOverlay = true
                        self.gameState.statusMessage = "已重置 LiDAR 追踪会话，请重新对准桌面扫描"
                    }
                }
                .store(in: &cancellables)

            gameState.deployPresetFortressSubject
                .receive(on: DispatchQueue.main)
                .sink { [weak self] in
                    MainActor.assumeIsolated {
                        guard let self = self, let anchor = self.arSessionManager?.tableAnchor else {
                            self?.gameState.statusMessage = "请先扫描并锁定桌面锚点，再部署预设堡垒"
                            return
                        }
                        self.combatManager?.deployPresetFortress(on: anchor)
                    }
                }
                .store(in: &cancellables)

            gameState.undoLastBuildingSubject
                .receive(on: DispatchQueue.main)
                .sink { [weak self] in
                    MainActor.assumeIsolated {
                        self?.combatManager?.undoLastBuilding()
                    }
                }
                .store(in: &cancellables)

            gameState.beginBattleSubject
                .receive(on: DispatchQueue.main)
                .sink { [weak self] in
                    MainActor.assumeIsolated {
                        self?.combatManager?.beginBattleIfReady()
                    }
                }
                .store(in: &cancellables)

            gameState.fireCannonSubject
                .receive(on: DispatchQueue.main)
                .sink { [weak self] in
                    MainActor.assumeIsolated {
                        guard let self = self, let anchor = self.arSessionManager?.tableAnchor else {
                            self?.gameState.statusMessage = "请先扫描并锁定桌面后再发射加农炮"
                            return
                        }
                        self.combatManager?.fireCannon(on: anchor, explicitAimTargetWorld: nil)
                    }
                }
                .store(in: &cancellables)

            gameState.spawnUnitSubject
                .receive(on: DispatchQueue.main)
                .sink { [weak self] payload in
                    MainActor.assumeIsolated {
                        guard let self = self, let anchor = self.arSessionManager?.tableAnchor else {
                            self?.gameState.statusMessage = "请先扫描并锁定桌面后再投放装甲单位"
                            return
                        }
                        self.combatManager?.deployUnits(kind: payload.kind, count: payload.count, on: anchor)
                    }
                }
                .store(in: &cancellables)

            gameState.rematchCurrentFortressSubject
                .receive(on: DispatchQueue.main)
                .sink { [weak self] in
                    MainActor.assumeIsolated {
                        guard let self = self, let anchor = self.arSessionManager?.tableAnchor else {
                            self?.gameState.statusMessage = "桌面锚点已丢失，请先重新锁定桌面"
                            return
                        }
                        self.combatManager?.rematchCurrentFortress(on: anchor, swapRoles: false)
                    }
                }
                .store(in: &cancellables)

            gameState.rematchSwapRolesSubject
                .receive(on: DispatchQueue.main)
                .sink { [weak self] in
                    MainActor.assumeIsolated {
                        guard let self = self, let anchor = self.arSessionManager?.tableAnchor else {
                            self?.gameState.statusMessage = "桌面锚点已丢失，请先重新锁定桌面"
                            return
                        }
                        if self.gameState.isMultiplayerConnected {
                            self.gameState.playerRole = self.gameState.playerRole.opposite
                            self.gameState.peerRole = self.gameState.playerRole.opposite
                        }
                        self.combatManager?.rematchCurrentFortress(on: anchor, swapRoles: true)
                    }
                }
                .store(in: &cancellables)

            gameState.hostRoomSubject
                .receive(on: DispatchQueue.main)
                .sink { [weak self] role in
                    MainActor.assumeIsolated {
                        self?.multiplayerManager?.hostRoom(preferredRole: role)
                    }
                }
                .store(in: &cancellables)

            gameState.startBrowsingRoomsSubject
                .receive(on: DispatchQueue.main)
                .sink { [weak self] in
                    MainActor.assumeIsolated {
                        self?.multiplayerManager?.startBrowsing()
                    }
                }
                .store(in: &cancellables)

            gameState.joinRoomSubject
                .receive(on: DispatchQueue.main)
                .sink { [weak self] code in
                    MainActor.assumeIsolated {
                        self?.multiplayerManager?.joinRoom(code: code)
                    }
                }
                .store(in: &cancellables)

            gameState.leaveRoomSubject
                .receive(on: DispatchQueue.main)
                .sink { [weak self] in
                    MainActor.assumeIsolated {
                        self?.multiplayerManager?.leaveRoom()
                    }
                }
                .store(in: &cancellables)

            gameState.selectRoleSubject
                .receive(on: DispatchQueue.main)
                .sink { [weak self] role in
                    MainActor.assumeIsolated {
                        self?.multiplayerManager?.selectLocalRole(role)
                    }
                }
                .store(in: &cancellables)

            gameState.swapRolesSubject
                .receive(on: DispatchQueue.main)
                .sink { [weak self] in
                    MainActor.assumeIsolated {
                        self?.multiplayerManager?.swapRoles()
                    }
                }
                .store(in: &cancellables)

            gameState.syncWorldMapSubject
                .receive(on: DispatchQueue.main)
                .sink { [weak self] in
                    MainActor.assumeIsolated {
                        self?.syncSharedWorldMapToPeer()
                    }
                }
                .store(in: &cancellables)

            gameState.resetBattlefieldSubject
                .receive(on: DispatchQueue.main)
                .sink { [weak self] in
                    MainActor.assumeIsolated {
                        guard let self = self else { return }
                        self.combatManager?.resetAll()
                        if self.gameState.hasTableAnchor {
                            self.gameState.mode = .defend
                            self.gameState.showLiDARMeshOverlay = false
                            self.gameState.statusMessage = "战场已清空，请重新放置建筑或点击「预设阵地」"
                        } else {
                            self.gameState.statusMessage = "战场已重置，请先锁定桌面锚点"
                        }
                    }
                }
                .store(in: &cancellables)
        }

        /// 处理用户轻点屏幕手势
        @objc func handleTap(_ recognizer: UITapGestureRecognizer) {
            guard let arView = recognizer.view as? ARView else { return }
            // 若当前展示结算弹窗或联机大厅，不穿透误触发 AR 点击；若参数抽屉展开则先收起抽屉
            guard !gameState.matchPhase.isFinished, !gameState.showMultiplayerLobby else { return }
            if gameState.showAntiGravityPanel {
                gameState.showAntiGravityPanel = false
                return
            }

            let location = recognizer.location(in: arView)

            switch gameState.mode {
            case .scan:
                arSessionManager?.lockTableAnchor(at: location)

            case .defend:
                guard let anchor = arSessionManager?.tableAnchor else {
                    arSessionManager?.lockTableAnchor(at: location)
                    return
                }
                guard let localPos = arSessionManager?.raycastDeskLocalPosition(from: location) else {
                    HapticManager.shared.warning()
                    gameState.statusMessage = "未命中作战桌面范围，请点击战术边界内的桌面区域"
                    return
                }
                let building = BuildingFactory.createBuilding(
                    kind: gameState.selectedBuilding,
                    at: localPos
                )
                combatManager?.registerBuilding(building, parentAnchor: anchor)

            case .attack:
                guard let anchor = arSessionManager?.tableAnchor else { return }
                let tapAimWorld = arSessionManager?.raycastWorldTarget(from: location)
                combatManager?.fireCannon(on: anchor, explicitAimTargetWorld: tapAimWorld)
            }
        }
    }
}
