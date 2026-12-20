import UIKit

/// 轻量级触觉反馈管理器：增强手机端桌面建造、发射炮弹、受击坍塌和胜负结算的操作手感
@MainActor
final class HapticManager {
    static let shared = HapticManager()

    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private let heavyImpact = UIImpactFeedbackGenerator(style: .heavy)
    private let notification = UINotificationFeedbackGenerator()

    private init() {
        prepareAll()
    }

    func prepareAll() {
        lightImpact.prepare()
        mediumImpact.prepare()
        heavyImpact.prepare()
        notification.prepare()
    }

    func tap() {
        lightImpact.impactOccurred()
        lightImpact.prepare()
    }

    func placeBuilding() {
        mediumImpact.impactOccurred(intensity: 0.85)
        mediumImpact.prepare()
    }

    func fireCannon() {
        heavyImpact.impactOccurred(intensity: 0.9)
        heavyImpact.prepare()
    }

    func explosion() {
        heavyImpact.impactOccurred(intensity: 1.0)
        heavyImpact.prepare()
    }

    func success() {
        notification.notificationOccurred(.success)
        notification.prepare()
    }

    func warning() {
        notification.notificationOccurred(.warning)
        notification.prepare()
    }

    func defeat() {
        notification.notificationOccurred(.error)
        notification.prepare()
    }
}
