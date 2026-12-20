import SwiftUI
import Combine

/// 游戏运行模式枚举
enum GameMode: String, CaseIterable, Identifiable {
    case scan = "扫描锁定"
    case defend = "防御部署"
    case attack = "装甲进攻"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .scan: return "viewfinder"
        case .defend: return "shield.lefthalf.filled"
        case .attack: return "scope"
        }
    }
}

/// 未来科幻防御设施类型（DEF-01 重机炮塔、03号双层堡垒城墙、特斯拉高压电弧塔、聚变指挥核心）
enum BuildingKind: String, CaseIterable, Identifiable, Codable {
    case turret = "重机炮塔"
    case wall = "双层城墙"
    case tower = "电弧高塔"
    case core = "聚变核心"

    var id: String { rawValue }

    var callsign: String {
        switch self {
        case .turret: return "DEF-01"
        case .wall: return "WALL-03"
        case .tower: return "TESLA"
        case .core: return "CORE"
        }
    }

    var systemImage: String {
        switch self {
        case .turret: return "scope"
        case .wall: return "shield.lefthalf.filled"
        case .tower: return "bolt.fill"
        case .core: return "atom"
        }
    }

    var shortHint: String {
        switch self {
        case .turret: return "DEF-TWR 01 双联重机炮·侧抛弹壳/炮口冲击环"
        case .wall: return "03号双层重甲栈道城墙 + 冰蓝能量胸墙"
        case .tower: return "特斯拉高压电弧塔·立体分支链式闪电劈击"
        case .core: return "三环聚变指挥核心·全毁即败"
        }
    }

    var maxHealth: Float {
        switch self {
        case .turret: return 145
        case .wall: return 220
        case .tower: return 175
        case .core: return 280
        }
    }

    var badgeColor: Color {
        switch self {
        case .turret: return .cyan
        case .wall: return .gray
        case .tower: return .indigo
        case .core: return .orange
        }
    }

    /// 可选本地 .usdz 真 3D 资产名（放入工程即可自动替换默认程序化模型）
    var usdzResourceName: String {
        switch self {
        case .turret: return "def_twr_01"
        case .wall: return "wall_03"
        case .tower: return "tesla_tower"
        case .core: return "fusion_core"
        }
    }
}

/// 未来科幻进攻方兵种枚举（重装电磁突击兵、MBT-X9 电磁主战坦克、VTOL-07 猎犬倾转炮艇）
enum AttackerUnitKind: String, CaseIterable, Identifiable, Codable {
    case mech = "重装突击兵"
    case tank = "MBT-X9 坦克"
    case drone = "VTOL-07 炮艇"

    var id: String { rawValue }

    var shortTitle: String {
        switch self {
        case .mech: return "重装突击兵 ×2"
        case .tank: return "MBT-X9 坦克"
        case .drone: return "VTOL-07 炮艇"
        }
    }

    var subtitle: String {
        switch self {
        case .mech: return "电磁步枪步战"
        case .tank: return "电磁轨道重炮"
        case .drone: return "四发倾转空袭"
        }
    }

    var maxHealth: Float {
        switch self {
        case .mech: return 74
        case .tank: return 150
        case .drone: return 68
        }
    }

    var moveSpeed: Float {
        switch self {
        case .mech: return 0.088
        case .tank: return 0.066
        case .drone: return 0.118
        }
    }

    var attackRange: Float {
        switch self {
        case .mech: return 0.160
        case .tank: return 0.230
        case .drone: return 0.190
        }
    }

    var attackDamage: Float {
        switch self {
        case .mech: return 14
        case .tank: return 30
        case .drone: return 16
        }
    }

    var attackInterval: Float {
        switch self {
        case .mech: return 0.72
        case .tank: return 1.45
        case .drone: return 0.68
        }
    }

    var cruiseAltitude: Float {
        switch self {
        case .mech: return 0.0
        case .tank: return 0.002
        case .drone: return 0.125
        }
    }

    var reserveCost: Int {
        switch self {
        case .mech: return 1
        case .tank: return 2
        case .drone: return 1
        }
    }

    var defaultBatchCount: Int {
        switch self {
        case .mech: return 2
        case .tank: return 1
        case .drone: return 2
        }
    }

    /// 可选本地 .usdz 真 3D 资产名（放入工程即可自动替换默认程序化模型）
    var usdzResourceName: String {
        switch self {
        case .mech: return "trooper"
        case .tank: return "mbt_x9"
        case .drone: return "vtol_hound"
        }
    }
}

/// 玩家在双人近场联机中的阵营身份（单人自由 / 进攻方 / 防守方）
enum PlayerRole: String, Codable, CaseIterable, Identifiable {
    case solo = "单人自由"
    case attacker = "进攻方"
    case defender = "防守方"

    var id: String { rawValue }

    var opposite: PlayerRole {
        switch self {
        case .attacker: return .defender
        case .defender: return .attacker
        case .solo: return .solo
        }
    }

    var badgeText: String {
        switch self {
        case .solo: return "单人"
        case .attacker: return "🔴 进攻方"
        case .defender: return "🔵 防守方"
        }
    }
}

/// 近场点对点联机连接状态（基于 Apple MultipeerConnectivity，无需互联网或 VPN）
enum MultiplayerStatus: Equatable {
    case offline
    case hosting(roomCode: String)
    case browsing
    case connected(roomCode: String, peerName: String)

    var isConnected: Bool {
        if case .connected = self { return true }
        return false
    }

    var isHostingOrConnected: Bool {
        switch self {
        case .hosting, .connected: return true
        case .offline, .browsing: return false
        }
    }

    var isActive: Bool {
        self != .offline
    }
}

/// 搜索到的附近同伴桌面 AR 联机房间
struct DiscoveredRoom: Identifiable, Equatable {
    let id: String
    let roomCode: String
    let hostName: String
    let hostRole: PlayerRole
}

/// 反重力参数快捷预设
enum AntiGravityPreset: String, CaseIterable, Identifiable {
    case earth = "标准 1G"
    case lowGravity = "低重稳态"
    case zeroGFloat = "强反重悬浮"

    var id: String { rawValue }
}

/// 攻防对局阶段与胜负判定结果
enum MatchPhase: Equatable {
    case preparing
    case fighting
    case attackerVictory(reason: String)
    case defenderVictory(reason: String)

    var isFinished: Bool {
        switch self {
        case .attackerVictory, .defenderVictory: return true
        case .preparing, .fighting: return false
        }
    }

    var isFighting: Bool { self == .fighting }

    var badgeTag: String {
        switch self {
        case .attackerVictory: return "OFFENSE VICTORY"
        case .defenderVictory: return "DEFENSE HELD"
        case .fighting: return "COMBAT ACTIVE"
        case .preparing: return "DEPLOYMENT"
        }
    }

    var winnerTitle: String {
        switch self {
        case .attackerVictory: return "进攻方胜利"
        case .defenderVictory: return "防守方胜利"
        case .fighting: return "装甲攻防激战中"
        case .preparing: return "战术部署"
        }
    }

    var outcomeReason: String {
        switch self {
        case .attackerVictory(let reason), .defenderVictory(let reason): return reason
        case .fighting: return "摧毁敌方聚变指挥核心或全部设施即可获胜"
        case .preparing: return "先通过 LiDAR 扫描锁定桌面并布置防线"
        }
    }
}

/// 单局结算统计数据
struct MatchSummary: Equatable {
    let destroyedBuildings: Int
    let initialBuildings: Int
    let eliminatedTroops: Int
    let shotsFired: Int
    let elapsedSeconds: Int
    let remainingCoreCount: Int
}

/// 全局游戏状态与 HUD 交互指令总线
@MainActor
final class GameState: ObservableObject {
    static let defaultShellBudget = 18
    static let defaultTroopBudget = 14
    static let defaultRoundDuration = 90

    // MARK: - 模式与交互状态
    @Published var mode: GameMode = .scan
    @Published var selectedBuilding: BuildingKind = .turret
    @Published var showLiDARMeshOverlay: Bool = true
    @Published var statusMessage: String = "请将 iPhone 对准真实桌面缓慢移动，待准星变绿后锁定桌面"
    @Published var trackingQualityText: String = "AR 初始化中..."
    @Published var isReticleHittingSurface: Bool = false

    // MARK: - 场景锚点与 LiDAR 统计
    @Published var hasTableAnchor: Bool = false
    @Published var lidarSupported: Bool = true
    @Published var meshAnchorCount: Int = 0
    @Published var planeAnchorCount: Int = 0
    @Published var detectedTableTiltDegrees: Float = 0.0

    // MARK: - 攻防对局状态与统计
    @Published var matchPhase: MatchPhase = .preparing
    @Published var matchSummary: MatchSummary? = nil
    @Published var buildingCount: Int = 0
    @Published var coreCount: Int = 0
    @Published var destroyedBuildingCount: Int = 0
    @Published var activeTroopCount: Int = 0
    @Published var eliminatedTroopCount: Int = 0
    @Published var activeProjectileCount: Int = 0
    @Published var remainingShells: Int = GameState.defaultShellBudget
    @Published var remainingTroopReserves: Int = GameState.defaultTroopBudget
    @Published var defenderEmergencyBuilds: Int = 5
    @Published var roundTimeRemaining: Int = GameState.defaultRoundDuration
    @Published var totalShotsFired: Int = 0
    @Published var aimAssistEnabled: Bool = true
    @Published var infiniteAmmoSandbox: Bool = false
    @Published var soundEffectsEnabled: Bool = true {
        didSet {
            SoundEffectsManager.shared.isEnabled = soundEffectsEnabled
        }
    }

    // MARK: - 双人近场点对点联机状态（免 VPN / 共享真实桌面 ARWorldMap）
    @Published var playerRole: PlayerRole = .solo
    @Published var peerRole: PlayerRole = .defender
    @Published var multiplayerStatus: MultiplayerStatus = .offline
    @Published var showMultiplayerLobby: Bool = false
    @Published var isRoomHost: Bool = false
    @Published var roomCode: String = ""
    @Published var peerDisplayName: String = ""
    @Published var discoveredRooms: [DiscoveredRoom] = []
    @Published var sharedWorldMapSynced: Bool = false

    var isMultiplayerConnected: Bool { multiplayerStatus.isConnected }
    var canControlDefend: Bool { !isMultiplayerConnected || playerRole == .defender }
    var canControlAttack: Bool { !isMultiplayerConnected || playerRole == .attacker }

    // MARK: - 反重力物理可调参数
    @Published var antiGravityEnabled: Bool = true
    @Published var showAntiGravityPanel: Bool = false
    @Published var gravityCompensationRatio: Float = 0.68
    @Published var hoverAltitude: Float = 0.014
    @Published var uprightKp: Float = 32.0
    @Published var uprightKi: Float = 7.0
    @Published var uprightKd: Float = 6.0
    @Published var ballisticLiftRatio: Float = 0.55
    @Published var debrisSlowFallDamping: Float = 6.5
    @Published var simulatedTiltDegrees: Float = 0.0

    // MARK: - 动作事件总线
    let lockDeskAnchorSubject = PassthroughSubject<Void, Never>()
    let restartARSessionSubject = PassthroughSubject<Void, Never>()
    let deployPresetFortressSubject = PassthroughSubject<Void, Never>()
    let undoLastBuildingSubject = PassthroughSubject<Void, Never>()
    let fireCannonSubject = PassthroughSubject<Void, Never>()
    let spawnUnitSubject = PassthroughSubject<(kind: AttackerUnitKind, count: Int), Never>()
    let beginBattleSubject = PassthroughSubject<Void, Never>()
    let rematchCurrentFortressSubject = PassthroughSubject<Void, Never>()
    let rematchSwapRolesSubject = PassthroughSubject<Void, Never>()
    let resetBattlefieldSubject = PassthroughSubject<Void, Never>()
    let hostRoomSubject = PassthroughSubject<PlayerRole, Never>()
    let startBrowsingRoomsSubject = PassthroughSubject<Void, Never>()
    let joinRoomSubject = PassthroughSubject<String, Never>()
    let leaveRoomSubject = PassthroughSubject<Void, Never>()
    let selectRoleSubject = PassthroughSubject<PlayerRole, Never>()
    let swapRolesSubject = PassthroughSubject<Void, Never>()
    let syncWorldMapSubject = PassthroughSubject<Void, Never>()

    // MARK: - HUD 触发方法

    func triggerLockDeskAnchor() {
        HapticManager.shared.tap()
        lockDeskAnchorSubject.send()
    }

    func triggerRestartARSession() {
        HapticManager.shared.tap()
        restartARSessionSubject.send()
    }

    func triggerDeployPresetFortress() {
        HapticManager.shared.placeBuilding()
        deployPresetFortressSubject.send()
    }

    func triggerUndoLastBuilding() {
        HapticManager.shared.tap()
        undoLastBuildingSubject.send()
    }

    func triggerFireCannon() {
        fireCannonSubject.send()
    }

    func triggerDeployUnit(_ kind: AttackerUnitKind, count: Int? = nil) {
        HapticManager.shared.tap()
        spawnUnitSubject.send((kind: kind, count: max(1, count ?? kind.defaultBatchCount)))
    }

    func triggerRematchCurrentFortress() {
        HapticManager.shared.success()
        rematchCurrentFortressSubject.send()
    }

    func triggerRematchSwapRoles() {
        HapticManager.shared.success()
        rematchSwapRolesSubject.send()
    }

    func triggerResetBattlefield() {
        HapticManager.shared.warning()
        resetBattlefieldSubject.send()
    }

    func triggerHostRoom(preferredRole: PlayerRole) {
        HapticManager.shared.tap()
        hostRoomSubject.send(preferredRole)
    }

    func triggerStartBrowsingRooms() {
        HapticManager.shared.tap()
        startBrowsingRoomsSubject.send()
    }

    func triggerJoinRoom(code: String) {
        HapticManager.shared.tap()
        joinRoomSubject.send(code)
    }

    func triggerLeaveRoom() {
        HapticManager.shared.tap()
        leaveRoomSubject.send()
    }

    func triggerSelectRole(_ role: PlayerRole) {
        HapticManager.shared.tap()
        selectRoleSubject.send(role)
    }

    func triggerSwapRoles() {
        HapticManager.shared.tap()
        swapRolesSubject.send()
    }

    func triggerSyncWorldMap() {
        HapticManager.shared.placeBuilding()
        syncWorldMapSubject.send()
    }

    var multiplayerInviteText: String {
        let myZh = playerRole == .attacker ? "进攻方" : (playerRole == .defender ? "防守方" : "房主")
        let oppZh = playerRole == .attacker ? "防守方" : "进攻方"
        let codeStr = roomCode.isEmpty ? "自动附近发现" : roomCode
        return "【TabletopSiegeAR 桌面AR攻防战】我已在附近创建免 VPN 近场联机房间「\(codeStr)」（我选\(myZh)，等你来当\(oppZh)，进房可随时互换！）。打开 TabletopSiegeAR 点右上角「联机」即可一键加入共享同一张桌面开战！"
    }

    func setMode(_ newMode: GameMode) {
        if newMode != .scan && !hasTableAnchor {
            HapticManager.shared.warning()
            statusMessage = "请先在「扫描锁定」下锁定真实桌面，使战区固定在桌面上"
            mode = .scan
            return
        }

        if newMode == .attack && buildingCount == 0 {
            HapticManager.shared.warning()
            statusMessage = "桌面上还没有防御设施，请放置建筑或点「一键部署现代堡垒」"
            mode = .defend
            showLiDARMeshOverlay = false
            return
        }

        HapticManager.shared.tap()
        mode = newMode
        switch newMode {
        case .scan:
            showLiDARMeshOverlay = true
            statusMessage = hasTableAnchor
                ? "桌面已 6DoF 锚定，移动手机即可 360° 环视；也可重新校准"
                : "缓慢扫视真实桌面，待准星变绿后点击「锁定当前桌面」"
        case .defend:
            showLiDARMeshOverlay = false
            if matchPhase.isFinished {
                matchPhase = .preparing
                matchSummary = nil
            }
            statusMessage = "轻点桌面部署「\(selectedBuilding.rawValue)」，或一键部署现代堡垒"
        case .attack:
            showLiDARMeshOverlay = false
            beginBattleSubject.send()
            statusMessage = coreCount > 0
                ? "装甲进攻开始！投放机甲/坦克/无人机，或轻点建筑炮击「聚变核心」"
                : "装甲进攻开始！投放机甲/坦克/无人机，或轻点任意建筑发射高爆炮弹"
        }
    }

    func applyPreset(_ preset: AntiGravityPreset) {
        HapticManager.shared.tap()
        switch preset {
        case .earth:
            antiGravityEnabled = false
            gravityCompensationRatio = 0.0
            hoverAltitude = 0.0
            ballisticLiftRatio = 0.0
            debrisSlowFallDamping = 0.5
            statusMessage = "已切换为「标准 1G 重力」"
        case .lowGravity:
            antiGravityEnabled = true
            gravityCompensationRatio = 0.68
            hoverAltitude = 0.014
            uprightKp = 32.0
            uprightKi = 7.0
            uprightKd = 6.0
            ballisticLiftRatio = 0.55
            debrisSlowFallDamping = 6.5
            statusMessage = "已切换为「低重稳态」：倾斜桌面竖直悬浮 + 缓弧炮弹 + 碎块慢落"
        case .zeroGFloat:
            antiGravityEnabled = true
            gravityCompensationRatio = 0.92
            hoverAltitude = 0.028
            uprightKp = 40.0
            uprightKi = 9.0
            uprightKd = 7.5
            ballisticLiftRatio = 0.80
            debrisSlowFallDamping = 10.5
            statusMessage = "已切换为「强反重悬浮」：高净空悬浮稳态 + 超长浮空弹道"
        }
    }

    func resetRoundSupplies() {
        remainingShells = Self.defaultShellBudget
        remainingTroopReserves = Self.defaultTroopBudget
        defenderEmergencyBuilds = 5
        roundTimeRemaining = Self.defaultRoundDuration
        totalShotsFired = 0
        eliminatedTroopCount = 0
        destroyedBuildingCount = 0
        matchSummary = nil
    }
}
