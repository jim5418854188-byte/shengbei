import SwiftUI

/// 弹窗内的结果内容：结果大字 + 传统名与组合 + 判词 + 两杯朝向 + 所问之事 + 操作。
/// 与开始、校准、掷杯在同一张卡片里切换，不是另一个整屏页面。
@MainActor
struct PopupResultView: View {
    let result: DivinationResult
    let question: String
    let source: ControlMode
    let firstFace: CupFace?
    let secondFace: CupFace?
    let onAgain: () -> Void
    let onHome: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            PopupPill(
                text: source == .simulated ? "模拟结果" : "\(source.title)驱动",
                kind: source == .simulated ? .warn : .blue
            )
            .padding(.top, 14)

            Text(result.title)
                .font(.system(size: 44, weight: .bold))
                .tracking(4)
                .foregroundStyle(result.popupTint)
                .padding(.top, 6)

            Text("\(result.traditionalName) · \(result.patternText)")
                .font(.system(size: 13))
                .foregroundStyle(PopupTheme.ink2)
                .padding(.top, 2)

            Text(result.verdict)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(PopupTheme.ink)
                .padding(.top, 8)

            CupRingView(
                angles: [firstFace == .convex ? 180 : 0, secondFace == .convex ? 180 : 0],
                faces: [firstFace, secondFace]
            )
            .padding(.top, 6)

            VStack(spacing: 2) {
                Text("所问之事")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(PopupTheme.ink3)
                Text(question.isEmpty ? "未填写问题" : question)
                    .font(.system(size: 13))
                    .foregroundStyle(PopupTheme.ink2)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .padding(.horizontal, 12)
            .background(
                PopupTheme.field,
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .padding(.top, 12)

            Text(result.explanation)
                .font(.system(size: 11.5))
                .foregroundStyle(PopupTheme.ink3)
                .padding(.top, 10)

            Button("再掷一次", action: onAgain)
                .buttonStyle(PopupPrimaryButtonStyle())
                .padding(.top, 14)
                .accessibilityIdentifier("popup.againButton")

            Button("返回首页", action: onHome)
                .buttonStyle(PopupGhostButtonStyle())
                .padding(.top, 10)

            Text("仅供娱乐，不构成任何决策建议。")
                .font(.system(size: 11.5))
                .foregroundStyle(PopupTheme.ink3)
                .padding(.top, 10)
        }
    }
}
