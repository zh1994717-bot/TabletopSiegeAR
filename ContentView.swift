import SwiftUI

/// 主界面视图：全屏 LiDAR 6DoF 实景 AR + 航空级极简军事战术 HUD
struct ContentView: View {
    @EnvironmentObject private var gameState: GameState
    @State private var preferredHostRole: PlayerRole = .attacker
    @State private var joinCodeInput: String = ""

    private let panelBg = Color(red: 0.04, green: 0.06, blue: 0.11).opacity(0.76)
    private let panelStrongBg = Color(red: 0.04, green: 0.07, blue: 0.12).opacity(0.92)
    private let borderLine = Color.white.opacity(0.16)

    var body: some View {
        ZStack {
            // 1. 全屏原生 ARKit + RealityKit + LiDAR 视图（真 6DoF 世界空间锁定）
            ARViewContainer()
                .ignoresSafeArea()

            // 2. 航空战术中心准星层（不拦截触摸）
            centerReticleLayer
                .allowsHitTesting(false)

            // 3. 安全区前景战术 HUD
            VStack(spacing: 8) {
                topTelemetryHUD
                Spacer(minLength: 8)

                if gameState.showAntiGravityPanel {
                    antiGravityTuningDrawer
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                bottomCommandDock
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .animation(.spring(response: 0.28, dampingFraction: 0.85), value: gameState.showAntiGravityPanel)
            .animation(.easeInOut(duration: 0.2), value: gameState.mode)

            // 4. 战报结算弹窗
            if gameState.matchPhase.isFinished {
                matchResultOverlay
                    .transition(.scale(scale: 0.94).combined(with: .opacity))
            }

            // 5. 双人免 VPN 近场联机大厅弹窗
            if gameState.showMultiplayerLobby {
                multiplayerLobbyOverlay
                    .transition(.scale(scale: 0.95).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.84), value: gameState.matchPhase)
        .animation(.spring(response: 0.28, dampingFraction: 0.86), value: gameState.showMultiplayerLobby)
    }

    // MARK: - 中心航空战术准星

    @ViewBuilder
    private var centerReticleLayer: some View {
        if gameState.mode == .scan {
            VStack(spacing: 8) {
                TacticalCornerReticle(
                    size: 62,
                    bracketLength: 14,
                    color: gameState.isReticleHittingSurface ? .green : .cyan
                )

                Text(
                    gameState.isReticleHittingSurface
                        ? String(format: "SURFACE READY // 倾角 %.1f°", gameState.detectedTableTiltDegrees)
                        : "SCANNING DESK // 缓慢扫视真实桌面"
                )
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(Color(red: 0.86, green: 0.96, blue: 1.0))
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(panelStrongBg, in: RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color.cyan.opacity(0.45), lineWidth: 1)
                )
            }
        } else if gameState.mode == .attack && !gameState.matchPhase.isFinished {
            VStack(spacing: 6) {
                TacticalCornerReticle(size: 42, bracketLength: 10, color: Color.red.opacity(0.85))
                Text("TAP TARGET // 轻点任意建筑炮击")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background(panelBg, in: RoundedRectangle(cornerRadius: 5))
            }
        }
    }

    // MARK: - 顶部极简遥测条

    private var topTelemetryHUD: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        telemetryItem(
                            dot: gameState.lidarSupported ? .cyan : .orange,
                            label: gameState.lidarSupported ? "LiDAR" : "PLANE",
                            value: "\(gameState.lidarSupported ? gameState.meshAnchorCount : gameState.planeAnchorCount)"
                        )

                        let effectiveTilt = max(gameState.detectedTableTiltDegrees, gameState.simulatedTiltDegrees)
                        telemetryItem(
                            dot: effectiveTilt >= 2.0 ? .purple : .green,
                            label: "TILT",
                            value: String(format: "%.1f°", effectiveTilt)
                        )

                        if gameState.coreCount > 0 {
                            telemetryItem(dot: .orange, label: "CORE", value: "\(gameState.coreCount)")
                        }
                        telemetryItem(dot: .blue, label: "BLDG", value: "\(gameState.buildingCount)")
                        telemetryItem(dot: .yellow, label: "UNIT", value: "\(gameState.activeTroopCount)")

                        if gameState.matchPhase.isFighting {
                            telemetryItem(
                                dot: (!gameState.infiniteAmmoSandbox && gameState.roundTimeRemaining <= 15) ? .red : .mint,
                                label: "TIME",
                                value: gameState.infiniteAmmoSandbox ? "∞" : formattedTime(gameState.roundTimeRemaining)
                            )
                        }
                    }
                }

                Button {
                    HapticManager.shared.tap()
                    gameState.soundEffectsEnabled.toggle()
                } label: {
                    Image(systemName: gameState.soundEffectsEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                        .font(.system(size: 11, weight: .bold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 5)
                        .background(
                            gameState.soundEffectsEnabled ? Color.cyan.opacity(0.20) : Color.white.opacity(0.08),
                            in: RoundedRectangle(cornerRadius: 7)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 7)
                                .stroke(gameState.soundEffectsEnabled ? Color.cyan.opacity(0.65) : borderLine, lineWidth: 1)
                        )
                        .foregroundStyle(gameState.soundEffectsEnabled ? .cyan : .white.opacity(0.55))
                }

                Button {
                    HapticManager.shared.tap()
                    gameState.showMultiplayerLobby = true
                } label: {
                    Label(
                        gameState.isMultiplayerConnected ? "联机 \(gameState.roomCode)" : "双人联机",
                        systemImage: "person.2.fill"
                    )
                    .font(.system(size: 10, weight: .bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(
                        gameState.isMultiplayerConnected ? Color.green.opacity(0.28) : Color.cyan.opacity(0.20),
                        in: RoundedRectangle(cornerRadius: 7)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 7)
                            .stroke(gameState.isMultiplayerConnected ? Color.green.opacity(0.85) : Color.cyan.opacity(0.65), lineWidth: 1)
                    )
                    .foregroundStyle(.white)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(panelBg, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(borderLine, lineWidth: 1))

            if gameState.isMultiplayerConnected {
                HStack(spacing: 6) {
                    Text(gameState.playerRole.badgeText)
                        .font(.system(size: 10, weight: .heavy))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            (gameState.playerRole == .attacker ? Color.red : Color.blue).opacity(0.28),
                            in: Capsule()
                        )
                        .foregroundStyle(.white)

                    Text("房间 \(gameState.roomCode) · \(gameState.peerDisplayName)")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.85))
                        .lineLimit(1)

                    Spacer()

                    Button("⇄ 换边") {
                        gameState.triggerSwapRoles()
                    }
                    .font(.system(size: 10, weight: .bold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 6))
                    .foregroundStyle(.white)

                    Button("同步桌面") {
                        gameState.triggerSyncWorldMap()
                    }
                    .font(.system(size: 10, weight: .bold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color.cyan.opacity(0.25), in: RoundedRectangle(cornerRadius: 6))
                    .foregroundStyle(.cyan)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(panelStrongBg, in: RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.cyan.opacity(0.45), lineWidth: 1))
            }

            HStack(spacing: 8) {
                Rectangle()
                    .fill(Color.cyan)
                    .frame(width: 2.5)
                Text(gameState.statusMessage)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.92))
                    .lineLimit(2)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(panelBg, in: RoundedRectangle(cornerRadius: 8))
        }
    }

    private func telemetryItem(dot: Color, label: String, value: String) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(dot)
                .frame(width: 6, height: 6)
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.58))
            Text(value)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(.white)
                .monospacedDigit()
        }
    }

    // MARK: - 可折叠反重力 PID 调参抽屉

    private var antiGravityTuningDrawer: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("ANTI-GRAVITY PID // 反重力与桌面倾角控制")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(Color(red: 0.90, green: 0.80, blue: 1.0))
                Spacer()
                Button("收起") {
                    gameState.showAntiGravityPanel = false
                }
                .font(.caption2.weight(.bold))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 6))
                .foregroundStyle(.white)
            }

            HStack(spacing: 6) {
                ForEach(AntiGravityPreset.allCases) { preset in
                    Button {
                        gameState.applyPreset(preset)
                    } label: {
                        Text(preset.rawValue)
                            .font(.caption2.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(Color.purple.opacity(0.24), in: RoundedRectangle(cornerRadius: 8))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.purple.opacity(0.5), lineWidth: 1))
                            .foregroundStyle(.white)
                    }
                }
            }

            ScrollView(.vertical, showsIndicators: true) {
                VStack(spacing: 7) {
                    parameterSlider(label: "建筑上浮补偿", valueText: "\(Int(gameState.gravityCompensationRatio * 100))%", value: $gameState.gravityCompensationRatio, range: 0.0...1.0)
                    parameterSlider(label: "竖直悬浮净空", valueText: String(format: "%.1f cm", gameState.hoverAltitude * 100), value: $gameState.hoverAltitude, range: 0.0...0.04)
                    parameterSlider(label: "弹道升力弧度", valueText: "\(Int(gameState.ballisticLiftRatio * 100))%", value: $gameState.ballisticLiftRatio, range: 0.0...0.88)
                    parameterSlider(label: "碎块缓落阻尼", valueText: String(format: "%.1f", gameState.debrisSlowFallDamping), value: $gameState.debrisSlowFallDamping, range: 0.0...12.0)
                    parameterSlider(label: "PID 刚度 Kp", valueText: String(format: "%.0f", gameState.uprightKp), value: $gameState.uprightKp, range: 10.0...60.0)
                    parameterSlider(label: "PID 积分 Ki", valueText: String(format: "%.1f", gameState.uprightKi), value: $gameState.uprightKi, range: 0.0...18.0)
                    parameterSlider(label: "PID 阻尼 Kd", valueText: String(format: "%.1f", gameState.uprightKd), value: $gameState.uprightKd, range: 1.0...14.0)
                    parameterSlider(label: "虚拟桌面倾角测试", valueText: String(format: "%.0f°", gameState.simulatedTiltDegrees), value: $gameState.simulatedTiltDegrees, range: 0.0...22.0, tint: .orange)
                }
            }
            .frame(maxHeight: 205)
        }
        .padding(12)
        .background(panelStrongBg, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.purple.opacity(0.5), lineWidth: 1))
    }

    private func parameterSlider(
        label: String,
        valueText: String,
        value: Binding<Float>,
        range: ClosedRange<Float>,
        tint: Color = .purple
    ) -> some View {
        VStack(spacing: 1) {
            HStack {
                Text(label)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.white.opacity(0.86))
                Spacer()
                Text(valueText)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(tint)
            }
            Slider(value: value, in: range)
                .tint(tint)
        }
    }

    // MARK: - 底部紧凑指挥台

    private var bottomCommandDock: some View {
        VStack(spacing: 8) {
            // 三段模式切换
            HStack(spacing: 4) {
                ForEach(GameMode.allCases) { mode in
                    let active = (gameState.mode == mode)
                    Button {
                        gameState.setMode(mode)
                    } label: {
                        Label(mode.rawValue, systemImage: mode.systemImage)
                            .font(.system(size: 11, weight: .bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(
                                active
                                    ? LinearGradient(colors: [Color.cyan.opacity(0.32), Color.blue.opacity(0.28)], startPoint: .top, endPoint: .bottom)
                                    : LinearGradient(colors: [.clear, .clear], startPoint: .top, endPoint: .bottom),
                                in: RoundedRectangle(cornerRadius: 8)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(active ? Color.cyan.opacity(0.6) : .clear, lineWidth: 1)
                            )
                            .foregroundStyle(active ? .white : .white.opacity(0.6))
                    }
                }
            }
            .padding(3)
            .background(Color.black.opacity(0.38), in: RoundedRectangle(cornerRadius: 10))

            // 模式专属操作区
            switch gameState.mode {
            case .scan:
                scanModeControls
            case .defend:
                defendModeControls
            case .attack:
                attackModeControls
            }

            Divider().overlay(Color.white.opacity(0.12))

            // 公共底栏
            HStack(spacing: 6) {
                Button {
                    HapticManager.shared.tap()
                    gameState.antiGravityEnabled.toggle()
                } label: {
                    Text(
                        gameState.antiGravityEnabled
                            ? "反重力 PID \(Int(gameState.gravityCompensationRatio * 100))%"
                            : "标准 1G 重力"
                    )
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(
                        gameState.antiGravityEnabled ? Color.purple.opacity(0.32) : Color.white.opacity(0.08),
                        in: RoundedRectangle(cornerRadius: 8)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(gameState.antiGravityEnabled ? Color.purple.opacity(0.85) : borderLine, lineWidth: 1)
                    )
                    .foregroundStyle(.white)
                }

                Button {
                    HapticManager.shared.tap()
                    gameState.showAntiGravityPanel.toggle()
                } label: {
                    Text("PID 调参")
                        .font(.system(size: 11, weight: .bold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(gameState.showAntiGravityPanel ? Color.purple.opacity(0.45) : Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(borderLine, lineWidth: 1))
                        .foregroundStyle(.white)
                }

                Text(
                    (gameState.isMultiplayerConnected && gameState.playerRole == .defender)
                        ? (gameState.infiniteAmmoSandbox ? "应急建 ∞" : "应急建 \(gameState.defenderEmergencyBuilds)")
                        : (gameState.infiniteAmmoSandbox ? "兵力 ∞" : "余兵 \(gameState.remainingTroopReserves)")
                )
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 7)
                    .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
                    .foregroundStyle(.white.opacity(0.85))

                Button(role: .destructive) {
                    gameState.triggerResetBattlefield()
                } label: {
                    Image(systemName: "trash")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(Color.red.opacity(0.24), in: RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.red.opacity(0.55), lineWidth: 1))
                        .foregroundStyle(Color(red: 1.0, green: 0.78, blue: 0.78))
                }
            }
        }
        .padding(10)
        .background(panelBg, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(borderLine, lineWidth: 1))
    }

    // MARK: - 扫描模式控件

    private var scanModeControls: some View {
        HStack(spacing: 6) {
            Button {
                gameState.triggerLockDeskAnchor()
            } label: {
                Label(gameState.hasTableAnchor ? "已锁定 · 重新校准" : "锁定当前桌面", systemImage: "scope")
                    .font(.system(size: 12, weight: .bold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
                    .background(
                        LinearGradient(
                            colors: gameState.isReticleHittingSurface
                                ? [Color.green, Color.teal]
                                : [Color.cyan, Color.blue],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        in: RoundedRectangle(cornerRadius: 10)
                    )
                    .foregroundStyle(.white)
            }

            Button {
                HapticManager.shared.tap()
                gameState.showLiDARMeshOverlay.toggle()
            } label: {
                Text("LiDAR 网格")
                    .font(.system(size: 11, weight: .bold))
                    .padding(.horizontal, 10)
                    .frame(height: 40)
                    .background(gameState.showLiDARMeshOverlay ? Color.cyan.opacity(0.26) : Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(gameState.showLiDARMeshOverlay ? Color.cyan.opacity(0.8) : borderLine, lineWidth: 1))
                    .foregroundStyle(.white)
            }

            Button {
                gameState.triggerRestartARSession()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.subheadline.weight(.bold))
                    .frame(width: 40, height: 40)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(borderLine, lineWidth: 1))
                    .foregroundStyle(.white)
            }
        }
    }

    // MARK: - 防御部署模式控件

    private var defendModeControls: some View {
        VStack(spacing: 7) {
            HStack(spacing: 5) {
                ForEach(BuildingKind.allCases) { kind in
                    let selected = (gameState.selectedBuilding == kind)
                    Button {
                        HapticManager.shared.tap()
                        gameState.selectedBuilding = kind
                        gameState.statusMessage = "已选「\(kind.rawValue)」(\(kind.shortHint))，轻点桌面部署"
                    } label: {
                        VStack(spacing: 2) {
                            Text(kind.callsign)
                                .font(.system(size: 9, weight: .heavy, design: .monospaced))
                                .foregroundStyle(.cyan)
                            Text(kind.rawValue)
                                .font(.system(size: 11, weight: .bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                            Text("HP \(Int(kind.maxHealth))")
                                .font(.system(size: 9, weight: .medium, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.65))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(
                            selected
                                ? LinearGradient(colors: [Color.cyan.opacity(0.28), Color.blue.opacity(0.36)], startPoint: .top, endPoint: .bottom)
                                : LinearGradient(colors: [Color.white.opacity(0.06), Color.white.opacity(0.06)], startPoint: .top, endPoint: .bottom),
                            in: RoundedRectangle(cornerRadius: 9)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 9)
                                .stroke(selected ? Color.cyan.opacity(0.9) : borderLine, lineWidth: 1)
                        )
                        .foregroundStyle(.white)
                    }
                }
            }

            HStack(spacing: 6) {
                Button {
                    gameState.triggerDeployPresetFortress()
                } label: {
                    Text("一键部署现代堡垒")
                        .font(.system(size: 12, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                        .background(LinearGradient(colors: [.indigo, .blue], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 9))
                        .foregroundStyle(.white)
                }

                Button("撤销") {
                    gameState.triggerUndoLastBuilding()
                }
                .font(.system(size: 11, weight: .bold))
                .padding(.horizontal, 12)
                .frame(height: 36)
                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(borderLine, lineWidth: 1))
                .foregroundStyle(.white)

                if gameState.buildingCount > 0 {
                    Button {
                        gameState.setMode(.attack)
                    } label: {
                        Text("开战")
                            .font(.system(size: 12, weight: .heavy))
                            .padding(.horizontal, 16)
                            .frame(height: 36)
                            .background(LinearGradient(colors: [.red, .orange], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 9))
                            .foregroundStyle(.white)
                    }
                }
            }
        }
    }

    // MARK: - 装甲进攻模式控件

    private var attackModeControls: some View {
        VStack(spacing: 7) {
            // 3 类现代战争装甲兵种投放
            HStack(spacing: 5) {
                ForEach(AttackerUnitKind.allCases) { unitKind in
                    Button {
                        gameState.triggerDeployUnit(unitKind)
                    } label: {
                        VStack(spacing: 2) {
                            Text(unitKind.shortTitle)
                                .font(.system(size: 11, weight: .bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            Text(unitKind.subtitle)
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(Color(red: 1.0, green: 0.85, blue: 0.45))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(
                            LinearGradient(colors: [Color.orange.opacity(0.24), Color.orange.opacity(0.14)], startPoint: .top, endPoint: .bottom),
                            in: RoundedRectangle(cornerRadius: 9)
                        )
                        .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.orange.opacity(0.48), lineWidth: 1))
                        .foregroundStyle(Color(red: 1.0, green: 0.96, blue: 0.85))
                    }
                }
            }

            HStack(spacing: 6) {
                Button {
                    gameState.triggerFireCannon()
                } label: {
                    Label(
                        gameState.infiniteAmmoSandbox
                            ? "发射高爆炮弹 (∞)"
                            : "发射高爆炮弹 (余\(gameState.remainingShells))",
                        systemImage: "bolt.fill"
                    )
                    .font(.system(size: 12, weight: .bold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
                    .background(LinearGradient(colors: [.red, .orange], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 10))
                    .foregroundStyle(.white)
                }

                Button {
                    HapticManager.shared.tap()
                    gameState.aimAssistEnabled.toggle()
                } label: {
                    Text("自瞄")
                        .font(.system(size: 11, weight: .bold))
                        .padding(.horizontal, 10)
                        .frame(height: 40)
                        .background(gameState.aimAssistEnabled ? Color.cyan.opacity(0.26) : Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(gameState.aimAssistEnabled ? Color.cyan.opacity(0.85) : borderLine, lineWidth: 1))
                        .foregroundStyle(.white)
                }

                Button {
                    HapticManager.shared.tap()
                    gameState.infiniteAmmoSandbox.toggle()
                } label: {
                    Text("无限")
                        .font(.system(size: 11, weight: .bold))
                        .padding(.horizontal, 10)
                        .frame(height: 40)
                        .background(gameState.infiniteAmmoSandbox ? Color.cyan.opacity(0.26) : Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(gameState.infiniteAmmoSandbox ? Color.cyan.opacity(0.85) : borderLine, lineWidth: 1))
                        .foregroundStyle(.white)
                }
            }
        }
    }

    // MARK: - 战报结算弹窗

    private var matchResultOverlay: some View {
        ZStack {
            Color.black.opacity(0.62)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                Text(gameState.matchPhase.badgeTag)
                    .font(.system(size: 10, weight: .heavy, design: .monospaced))
                    .tracking(2)
                    .foregroundStyle(.cyan)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .overlay(Capsule().stroke(Color.cyan.opacity(0.55), lineWidth: 1))

                VStack(spacing: 5) {
                    Text(gameState.matchPhase.winnerTitle)
                        .font(.title2.weight(.heavy))
                        .foregroundStyle(.white)
                    Text(gameState.matchPhase.outcomeReason)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.82))
                        .multilineTextAlignment(.center)
                }

                if let summary = gameState.matchSummary {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        summaryCard(title: "摧毁设施", value: "\(summary.destroyedBuildings) / \(summary.initialBuildings)")
                        summaryCard(title: "击毁装甲单位", value: "\(summary.eliminatedTroops) 台")
                        summaryCard(title: "发射高爆弹", value: "\(summary.shotsFired) 发")
                        summaryCard(title: "作战耗时", value: formattedTime(summary.elapsedSeconds))
                    }
                }

                HStack(spacing: 8) {
                    Button {
                        gameState.triggerRematchCurrentFortress()
                    } label: {
                        Text("原阵地再战")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(LinearGradient(colors: [.red, .orange], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 11))
                            .foregroundStyle(.white)
                    }

                    if gameState.isMultiplayerConnected {
                        Button {
                            gameState.triggerRematchSwapRoles()
                        } label: {
                            Text("⇄ 换边再战")
                                .font(.subheadline.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(LinearGradient(colors: [.indigo, .purple], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 11))
                                .foregroundStyle(.white)
                        }
                    }

                    Button {
                        gameState.triggerResetBattlefield()
                    } label: {
                        Text("清空重建")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(LinearGradient(colors: [.cyan, .blue], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 11))
                            .foregroundStyle(.white)
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: 340)
            .background(panelStrongBg, in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.cyan.opacity(0.5), lineWidth: 1))
            .padding(.horizontal, 24)
        }
    }

    // MARK: - 双人免 VPN 近场联机大厅弹窗

    private var multiplayerLobbyOverlay: some View {
        ZStack {
            Color.black.opacity(0.68)
                .ignoresSafeArea()
                .onTapGesture { gameState.showMultiplayerLobby = false }

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("双人免 VPN 近场联机大厅")
                            .font(.headline.weight(.heavy))
                            .foregroundStyle(.white)
                        Text("通过 Wi-Fi / 蓝牙直连同桌 iPhone，零 VPN 共享真实桌面开战")
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.72))
                    }
                    Spacer()
                    Button("关闭") {
                        gameState.showMultiplayerLobby = false
                    }
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 7))
                    .foregroundStyle(.white)
                }

                if gameState.multiplayerStatus.isHostingOrConnected {
                    // 已建房 / 已连线视图
                    VStack(spacing: 8) {
                        Text("ROOM CODE // 房间号（同伴打开本 App 即可自动发现或输入加入）")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundStyle(.cyan.opacity(0.85))
                        Text(gameState.roomCode.isEmpty ? "----" : gameState.roomCode)
                            .font(.system(size: 28, weight: .black, design: .monospaced))
                            .tracking(6)
                            .foregroundStyle(.cyan)
                        Text(
                            gameState.isMultiplayerConnected
                                ? "已连接同伴：\(gameState.peerDisplayName)（\(gameState.sharedWorldMapSynced ? "真实桌面已对齐" : "可点下方同步共享桌面")）"
                                : "正在等待附近同伴加入房间..."
                        )
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.8))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(12)
                    .background(Color.cyan.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.cyan.opacity(0.45), lineWidth: 1))

                    HStack(spacing: 8) {
                        ShareLink(item: gameState.multiplayerInviteText) {
                            Label("分享邀请给同伴", systemImage: "square.and.arrow.up")
                                .font(.caption.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(LinearGradient(colors: [.green, .teal], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 9))
                                .foregroundStyle(.white)
                        }

                        if gameState.isMultiplayerConnected {
                            Button {
                                gameState.triggerSyncWorldMap()
                            } label: {
                                Label("同步真实桌面", systemImage: "arkit")
                                    .font(.caption.weight(.bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                                    .background(LinearGradient(colors: [.cyan, .blue], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 9))
                                    .foregroundStyle(.white)
                            }
                        }
                    }

                    // 攻防阵营自由选择卡片
                    HStack(spacing: 8) {
                        roleSlotCard(
                            title: "🔴 进攻方",
                            subtitle: "突击兵/MBT-X9/VTOL + 炮击",
                            isSelected: gameState.playerRole == .attacker,
                            accent: .red
                        ) {
                            gameState.triggerSelectRole(.attacker)
                        }

                        roleSlotCard(
                            title: "🔵 防守方",
                            subtitle: "重机炮/电弧塔/03城墙 + 增援",
                            isSelected: gameState.playerRole == .defender,
                            accent: .blue
                        ) {
                            gameState.triggerSelectRole(.defender)
                        }
                    }

                    HStack(spacing: 8) {
                        Button {
                            gameState.triggerSwapRoles()
                        } label: {
                            Text("⇄ 一键攻防互换")
                                .font(.caption.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(LinearGradient(colors: [.indigo, .purple], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 9))
                                .foregroundStyle(.white)
                        }

                        Button(role: .destructive) {
                            gameState.triggerLeaveRoom()
                        } label: {
                            Text("退出联机")
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .background(Color.red.opacity(0.24), in: RoundedRectangle(cornerRadius: 9))
                                .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.red.opacity(0.55), lineWidth: 1))
                                .foregroundStyle(.white)
                        }
                    }
                } else {
                    // 未连线视图：建房（自选攻/防）或搜索附近房间加入
                    VStack(alignment: .leading, spacing: 8) {
                        Text("创建房间时我的首选阵营（同伴加入自动分配另一方，随时可换）")
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.75))

                        HStack(spacing: 6) {
                            Button {
                                preferredHostRole = .attacker
                            } label: {
                                Text("🔴 我当进攻方")
                                    .font(.caption.weight(.bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                                    .background(preferredHostRole == .attacker ? Color.red.opacity(0.32) : Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
                                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(preferredHostRole == .attacker ? Color.red : borderLine, lineWidth: 1))
                                    .foregroundStyle(.white)
                            }
                            Button {
                                preferredHostRole = .defender
                            } label: {
                                Text("🔵 我当防守方")
                                    .font(.caption.weight(.bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                                    .background(preferredHostRole == .defender ? Color.blue.opacity(0.32) : Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
                                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(preferredHostRole == .defender ? Color.blue : borderLine, lineWidth: 1))
                                    .foregroundStyle(.white)
                            }
                        }

                        Button {
                            gameState.triggerHostRoom(preferredRole: preferredHostRole)
                        } label: {
                            Text("创建免 VPN 联机房间")
                                .font(.subheadline.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .background(LinearGradient(colors: [.red, .orange], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 10))
                                .foregroundStyle(.white)
                        }

                        Divider().overlay(Color.white.opacity(0.14))

                        HStack(spacing: 6) {
                            TextField("输入 4 位房间号", text: $joinCodeInput)
                                .textInputAutocapitalization(.characters)
                                .autocorrectionDisabled()
                                .font(.system(size: 13, weight: .bold, design: .monospaced))
                                .padding(.horizontal, 10)
                                .frame(height: 38)
                                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
                                .foregroundStyle(.white)

                            Button("加入") {
                                gameState.triggerJoinRoom(code: joinCodeInput)
                            }
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 14)
                            .frame(height: 38)
                            .background(LinearGradient(colors: [.cyan, .blue], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 9))
                            .foregroundStyle(.white)

                            Button("搜附近") {
                                gameState.triggerStartBrowsingRooms()
                            }
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 10)
                            .frame(height: 38)
                            .background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 9))
                            .foregroundStyle(.cyan)
                        }

                        if !gameState.discoveredRooms.isEmpty {
                            VStack(spacing: 6) {
                                ForEach(gameState.discoveredRooms) { room in
                                    Button {
                                        gameState.triggerJoinRoom(code: room.roomCode)
                                    } label: {
                                        HStack {
                                            Text("房间 \(room.roomCode)")
                                                .font(.system(size: 12, weight: .heavy, design: .monospaced))
                                                .foregroundStyle(.cyan)
                                            Text("\(room.hostName)（房主：\(room.hostRole.rawValue)）")
                                                .font(.caption2)
                                                .foregroundStyle(.white.opacity(0.85))
                                            Spacer()
                                            Text("加入")
                                                .font(.caption2.weight(.bold))
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .background(Color.green.opacity(0.28), in: RoundedRectangle(cornerRadius: 6))
                                                .foregroundStyle(.green)
                                        }
                                        .padding(9)
                                        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 9))
                                        .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.cyan.opacity(0.35), lineWidth: 1))
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(18)
            .frame(maxWidth: 360)
            .background(panelStrongBg, in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.cyan.opacity(0.55), lineWidth: 1))
            .padding(.horizontal, 18)
        }
    }

    private func roleSlotCard(
        title: String,
        subtitle: String,
        isSelected: Bool,
        accent: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Text(title)
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.system(size: 9))
                    .foregroundStyle(.white.opacity(0.72))
                    .multilineTextAlignment(.center)
                Text(isSelected ? "当前我的阵营" : "点击切换此方")
                    .font(.system(size: 10, weight: .bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(isSelected ? accent.opacity(0.45) : Color.white.opacity(0.10), in: Capsule())
                    .foregroundStyle(.white)
            }
            .frame(maxWidth: .infinity)
            .padding(9)
            .background(isSelected ? accent.opacity(0.18) : Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 11))
            .overlay(RoundedRectangle(cornerRadius: 11).stroke(isSelected ? accent : borderLine, lineWidth: 1.2))
        }
    }

    private func summaryCard(title: String, value: String) -> some View {
        VStack(spacing: 3) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.65))
            Text(value)
                .font(.system(size: 15, weight: .bold, design: .monospaced))
                .foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 9)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(borderLine, lineWidth: 1))
    }

    private func formattedTime(_ seconds: Int) -> String {
        let clamped = max(0, seconds)
        return String(format: "%02d:%02d", clamped / 60, clamped % 60)
    }
}

/// 航空战术四角括号准星组件（简洁硬核科技风格）
private struct TacticalCornerReticle: View {
    let size: CGFloat
    let bracketLength: CGFloat
    let color: Color

    var body: some View {
        ZStack {
            CornerBracketPath(length: bracketLength)
                .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .square))
                .frame(width: size, height: size)

            Circle()
                .fill(Color.white)
                .frame(width: 5, height: 5)
                .shadow(color: color, radius: 4)
        }
    }
}

private struct CornerBracketPath: Shape {
    let length: CGFloat

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let l = length
        // 左上
        p.move(to: CGPoint(x: rect.minX, y: rect.minY + l))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.minX + l, y: rect.minY))
        // 右上
        p.move(to: CGPoint(x: rect.maxX - l, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + l))
        // 左下
        p.move(to: CGPoint(x: rect.minX, y: rect.maxY - l))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX + l, y: rect.maxY))
        // 右下
        p.move(to: CGPoint(x: rect.maxX - l, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - l))
        return p
    }
}
