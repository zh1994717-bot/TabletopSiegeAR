import Foundation
import MultipeerConnectivity
import UIKit

/// 双人近场点对点联机同步数据包（基于 Apple MultipeerConnectivity，无需互联网或 VPN）
enum MultiplayerPacket: Codable {
    case roleSync(hostRole: PlayerRole, guestRole: PlayerRole, notice: String)
    case placeBuilding(kind: BuildingKind, x: Float, y: Float, z: Float, isEmergency: Bool)
    case undoBuilding
    case presetFortress
    case clearBattlefield
    case startBattle(infinite: Bool)
    case deployUnits(kind: AttackerUnitKind, positions: [[Float]])
    case fireCannon(localStart: [Float], localVelocity: [Float])
    case antiGravitySync(
        enabled: Bool,
        comp: Float,
        hover: Float,
        lift: Float,
        damp: Float,
        kp: Float,
        ki: Float,
        kd: Float,
        simTilt: Float
    )
    case rematch(swapRoles: Bool)
    case sharedWorldMap(mapData: Data, anchorMatrix: [Float])
}

/// 零 VPN 近场点对点共享 AR 联机管理器
/// 通过 Apple 原生 Wi-Fi Direct / 蓝牙（MultipeerConnectivity）在两台 iPhone 之间直连：
/// - 支持 4 位房间号创建、附近房间自动发现、自由选择/一键互换攻防阵营；
/// - 支持导出与同步 ARWorldMap，让同桌两位玩家从不同角度看同一张桌面上的同一套 3D 堡垒与炮火。
@MainActor
final class MultiplayerManager: NSObject {
    private static let serviceType = "tabletopsiege"

    private weak var gameState: GameState?
    private let localPeerID: MCPeerID
    private var session: MCSession
    private var advertiser: MCNearbyServiceAdvertiser?
    private var browser: MCNearbyServiceBrowser?

    private var discoveredPeersByCode: [String: MCPeerID] = [:]
    private var discoveredMetaByPeer: [MCPeerID: DiscoveredRoom] = [:]
    private var pendingJoinRoomCode: String?
    private var hostPreferredRole: PlayerRole = .attacker

    /// 收到远端联机数据包回调（由 ARViewContainer 派发至 CombatManager / ARSessionManager）
    var onReceivePacket: ((MultiplayerPacket) -> Void)?

    /// 当有同伴刚连入房主房间时触发（便于房主自动同步当前阵地与可选空间地图）
    var onPeerConnectedAsHost: (() -> Void)?

    init(gameState: GameState) {
        self.gameState = gameState
        let deviceName = UIDevice.current.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let displayName = deviceName.isEmpty ? "iPhone指挥官" : String(deviceName.prefix(18))
        self.localPeerID = MCPeerID(displayName: displayName)
        self.session = MCSession(peer: localPeerID, securityIdentity: nil, encryptionPreference: .required)
        super.init()
        self.session.delegate = self
    }

    // MARK: - 创建、搜索、加入与断开

    func hostRoom(preferredRole: PlayerRole) {
        stopDiscoveryAndSession()
        recreateSession()

        let role = (preferredRole == .solo) ? .attacker : preferredRole
        let code = Self.generateRoomCode()
        hostPreferredRole = role

        advertiser = MCNearbyServiceAdvertiser(
            peer: localPeerID,
            discoveryInfo: ["room": code, "role": role.rawValue],
            serviceType: Self.serviceType
        )
        advertiser?.delegate = self
        advertiser?.startAdvertisingPeer()

        gameState?.isRoomHost = true
        gameState?.roomCode = code
        gameState?.playerRole = role
        gameState?.peerRole = role.opposite
        gameState?.multiplayerStatus = .hosting(roomCode: code)
        gameState?.sharedWorldMapSynced = false
        gameState?.statusMessage = "已创建免 VPN 联机房间「\(code)」（我选\(role.rawValue)），等待附近同伴加入..."
    }

    func startBrowsing() {
        stopDiscoveryAndSession()
        recreateSession()
        discoveredPeersByCode.removeAll()
        discoveredMetaByPeer.removeAll()
        gameState?.discoveredRooms = []

        browser = MCNearbyServiceBrowser(peer: localPeerID, serviceType: Self.serviceType)
        browser?.delegate = self
        browser?.startBrowsingForPeers()

        gameState?.isRoomHost = false
        gameState?.multiplayerStatus = .browsing
        gameState?.statusMessage = "正在通过 Wi-Fi / 蓝牙搜索附近同伴的桌面 AR 房间（无需 VPN）..."
    }

    func joinRoom(code rawCode: String) {
        let code = rawCode.uppercased().filter { $0.isLetter || $0.isNumber }
        guard code.count >= 4 else {
            gameState?.statusMessage = "请输入 4 位同伴房间号，或在下方附近列表中直接点击加入"
            return
        }

        if let peer = discoveredPeersByCode[code] {
            invitePeer(peer, roomCode: code)
            return
        }

        pendingJoinRoomCode = code
        if browser == nil {
            startBrowsing()
        }
        gameState?.roomCode = code
        gameState?.statusMessage = "正在搜索附近房间「\(code)」..."
    }

    func leaveRoom() {
        stopDiscoveryAndSession()
        recreateSession()
        discoveredPeersByCode.removeAll()
        discoveredMetaByPeer.removeAll()
        pendingJoinRoomCode = nil

        gameState?.isRoomHost = false
        gameState?.roomCode = ""
        gameState?.peerDisplayName = ""
        gameState?.playerRole = .solo
        gameState?.peerRole = .defender
        gameState?.discoveredRooms = []
        gameState?.multiplayerStatus = .offline
        gameState?.sharedWorldMapSynced = false
        gameState?.statusMessage = "已退出近场联机，切回单人自由演练模式"
    }

    func teardown() {
        stopDiscoveryAndSession()
    }

    // MARK: - 阵营自由选择与互换

    func selectLocalRole(_ newRole: PlayerRole) {
        guard newRole == .attacker || newRole == .defender, let gs = gameState else { return }
        gs.playerRole = newRole
        gs.peerRole = newRole.opposite

        if gs.isMultiplayerConnected {
            let hostR = gs.isRoomHost ? newRole : newRole.opposite
            let guestR = hostR.opposite
            send(.roleSync(hostRole: hostR, guestRole: guestR, notice: "\(localPeerID.displayName) 切换为「\(newRole.rawValue)」"))
        } else if case .hosting(let code) = gs.multiplayerStatus {
            // 尚未连入同伴时更新广播信息中的房主阵营
            hostPreferredRole = newRole
            advertiser?.stopAdvertisingPeer()
            advertiser = MCNearbyServiceAdvertiser(
                peer: localPeerID,
                discoveryInfo: ["room": code, "role": newRole.rawValue],
                serviceType: Self.serviceType
            )
            advertiser?.delegate = self
            advertiser?.startAdvertisingPeer()
        }
        applyModeForCurrentRole()
        gs.statusMessage = "已切换为「\(newRole.rawValue)」"
    }

    func swapRoles() {
        guard let gs = gameState else { return }
        let target: PlayerRole = (gs.playerRole == .attacker) ? .defender : .attacker
        selectLocalRole(target)
    }

    // MARK: - 数据包收发

    func send(_ packet: MultiplayerPacket) {
        let peers = session.connectedPeers
        guard !peers.isEmpty else { return }
        guard let data = try? JSONEncoder().encode(packet) else { return }
        try? session.send(data, toPeers: peers, with: .reliable)
    }

    private func invitePeer(_ peer: MCPeerID, roomCode: String) {
        guard let browser = browser else { return }
        pendingJoinRoomCode = nil
        gameState?.roomCode = roomCode
        gameState?.statusMessage = "正在连接同伴房间「\(roomCode)」(\(peer.displayName))..."
        browser.invitePeer(peer, to: session, withContext: roomCode.data(using: .utf8), timeout: 15)
    }

    private func applyModeForCurrentRole() {
        guard let gs = gameState, gs.hasTableAnchor else { return }
        if gs.playerRole == .defender {
            gs.mode = .defend
            gs.showLiDARMeshOverlay = false
        } else if gs.playerRole == .attacker && gs.buildingCount > 0 {
            gs.mode = .attack
            gs.showLiDARMeshOverlay = false
        }
    }

    private func stopDiscoveryAndSession() {
        advertiser?.stopAdvertisingPeer()
        advertiser?.delegate = nil
        advertiser = nil
        browser?.stopBrowsingForPeers()
        browser?.delegate = nil
        browser = nil
        session.disconnect()
    }

    private func recreateSession() {
        session.delegate = nil
        session = MCSession(peer: localPeerID, securityIdentity: nil, encryptionPreference: .required)
        session.delegate = self
    }

    private static func generateRoomCode() -> String {
        let chars = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        return String((0..<4).compactMap { _ in chars.randomElement() })
    }
}

// MARK: - MCSessionDelegate (nonisolated -> MainActor)

extension MultiplayerManager: MCSessionDelegate {
    nonisolated func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
        let peerName = peerID.displayName
        Task { @MainActor [weak self] in
            guard let self = self, let gs = self.gameState else { return }
            switch state {
            case .connected:
                let code = gs.roomCode.isEmpty ? "NEAR" : gs.roomCode
                gs.peerDisplayName = peerName
                gs.multiplayerStatus = .connected(roomCode: code, peerName: peerName)
                if gs.isRoomHost {
                    let hostR: PlayerRole = (gs.playerRole == .solo) ? self.hostPreferredRole : gs.playerRole
                    let guestR = hostR.opposite
                    gs.playerRole = hostR
                    gs.peerRole = guestR
                    self.send(.roleSync(hostRole: hostR, guestRole: guestR, notice: "\(peerName) 已加入，自动分配为「\(guestR.rawValue)」"))
                    gs.statusMessage = "同伴「\(peerName)」已连入房间「\(code)」（我：\(hostR.rawValue) / 对方：\(guestR.rawValue)）"
                    self.onPeerConnectedAsHost?()
                } else {
                    gs.statusMessage = "已成功连入同伴房间「\(code)」(\(peerName))！等待同步阵营与桌面"
                }
                HapticManager.shared.success()

            case .connecting:
                gs.statusMessage = "正在与「\(peerName)」建立免 VPN 点对点连接..."

            case .notConnected:
                if gs.isMultiplayerConnected {
                    gs.peerDisplayName = ""
                    if gs.isRoomHost && !gs.roomCode.isEmpty {
                        gs.multiplayerStatus = .hosting(roomCode: gs.roomCode)
                        gs.statusMessage = "同伴「\(peerName)」已断开连接，房间「\(gs.roomCode)」继续等待重连"
                    } else {
                        gs.multiplayerStatus = .offline
                        gs.playerRole = .solo
                        gs.statusMessage = "与房主「\(peerName)」的连接已断开，已回到单人模式"
                    }
                    HapticManager.shared.warning()
                }

            @unknown default:
                break
            }
        }
    }

    nonisolated func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
        guard let packet = try? JSONDecoder().decode(MultiplayerPacket.self, from: data) else { return }
        Task { @MainActor [weak self] in
            guard let self = self, let gs = self.gameState else { return }
            if case .roleSync(let hostRole, let guestRole, let notice) = packet {
                gs.playerRole = gs.isRoomHost ? hostRole : guestRole
                gs.peerRole = gs.playerRole.opposite
                if !notice.isEmpty { gs.statusMessage = "【联机】\(notice)" }
                self.applyModeForCurrentRole()
                return
            }
            self.onReceivePacket?(packet)
        }
    }

    nonisolated func session(_ session: MCSession, didReceive stream: InputStream, withName streamName: String, fromPeer peerID: MCPeerID) {}
    nonisolated func session(_ session: MCSession, didStartReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, with progress: Progress) {}
    nonisolated func session(_ session: MCSession, didFinishReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, at localURL: URL?, withError error: Error?) {}
}

// MARK: - MCNearbyServiceAdvertiserDelegate & MCNearbyServiceBrowserDelegate

extension MultiplayerManager: MCNearbyServiceAdvertiserDelegate {
    nonisolated func advertiser(
        _ advertiser: MCNearbyServiceAdvertiser,
        didReceiveInvitationFromPeer peerID: MCPeerID,
        withContext context: Data?,
        invitationHandler: @escaping (Bool, MCSession?) -> Void
    ) {
        Task { @MainActor [weak self] in
            guard let self = self else {
                invitationHandler(false, nil)
                return
            }
            // 双人对战上限 1 位同伴，自动接纳同房间号邀请
            let accept = self.session.connectedPeers.isEmpty
            invitationHandler(accept, accept ? self.session : nil)
        }
    }

    nonisolated func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didNotStartAdvertisingPeer error: Error) {
        let msg = error.localizedDescription
        Task { @MainActor [weak self] in
            self?.gameState?.statusMessage = "本地网络广播失败：\(msg)（请在系统设置允许本地网络权限）"
        }
    }
}

extension MultiplayerManager: MCNearbyServiceBrowserDelegate {
    nonisolated func browser(_ browser: MCNearbyServiceBrowser, foundPeer peerID: MCPeerID, withDiscoveryInfo info: [String: String]?) {
        let code = (info?["room"] ?? "NEAR").uppercased()
        let roleRaw = info?["role"] ?? PlayerRole.attacker.rawValue
        let role = PlayerRole(rawValue: roleRaw) ?? .attacker
        let peerName = peerID.displayName

        Task { @MainActor [weak self] in
            guard let self = self else { return }
            let room = DiscoveredRoom(id: "\(code)_\(peerName)", roomCode: code, hostName: peerName, hostRole: role)
            self.discoveredPeersByCode[code] = peerID
            self.discoveredMetaByPeer[peerID] = room
            self.gameState?.discoveredRooms = Array(self.discoveredMetaByPeer.values).sorted { $0.roomCode < $1.roomCode }

            if let pending = self.pendingJoinRoomCode, pending == code {
                self.invitePeer(peerID, roomCode: code)
            }
        }
    }

    nonisolated func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            if let old = self.discoveredMetaByPeer.removeValue(forKey: peerID) {
                self.discoveredPeersByCode.removeValue(forKey: old.roomCode)
            }
            self.gameState?.discoveredRooms = Array(self.discoveredMetaByPeer.values).sorted { $0.roomCode < $1.roomCode }
        }
    }

    nonisolated func browser(_ browser: MCNearbyServiceBrowser, didNotStartBrowsingForPeers error: Error) {
        let msg = error.localizedDescription
        Task { @MainActor [weak self] in
            self?.gameState?.statusMessage = "搜索附近房间失败：\(msg)（请在系统设置允许本地网络权限）"
        }
    }
}
