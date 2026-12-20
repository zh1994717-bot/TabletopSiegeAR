import SwiftUI
import UIKit

/// 应用入口点：桌面 AR 攻防战（Tabletop Siege AR）
/// 目标平台：iOS 17+，推荐配备 LiDAR 扫描仪的 iPhone Pro 系列设备。
@main
struct TabletopSiegeARApp: App {
    @StateObject private var gameState = GameState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(gameState)
                .statusBarHidden(true)
                .onAppear {
                    // AR 扫描与对战过程中保持屏幕常亮，避免自动息屏中断追踪
                    UIApplication.shared.isIdleTimerDisabled = true
                }
                .onDisappear {
                    UIApplication.shared.isIdleTimerDisabled = false
                }
        }
    }
}
