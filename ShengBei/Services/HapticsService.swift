import Foundation
import UIKit

/// 轻量触觉反馈。所有方法都受设置里的「触觉反馈」开关控制。
@MainActor
final class HapticsService {
    private let impact = UIImpactFeedbackGenerator(style: .soft)
    private let notification = UINotificationFeedbackGenerator()

    func prepare() {
        impact.prepare()
        notification.prepare()
    }

    /// 检测到翻转开始。
    func throwStarted(enabled: Bool) {
        guard enabled else { return }
        impact.impactOccurred(intensity: 0.55)
    }

    /// 某一掷落定。
    func cupSettled(enabled: Bool) {
        guard enabled else { return }
        impact.impactOccurred(intensity: 0.85)
    }

    /// 最终结果揭晓。
    func result(enabled: Bool) {
        guard enabled else { return }
        notification.notificationOccurred(.success)
    }

    /// 无效动作 / 暂停警告。
    func warning(enabled: Bool) {
        guard enabled else { return }
        notification.notificationOccurred(.warning)
    }
}
