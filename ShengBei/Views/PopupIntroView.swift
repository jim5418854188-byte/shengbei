import SwiftUI

/// 弹窗第一屏：圣杯 / 可以，就现在。/ 两杯圆环 / 问题输入 / 输入方式 / 现在开始。
/// 所有内容都在同一张卡片里，没有单独的首页页面。
@MainActor
struct PopupIntroView: View {
    @EnvironmentObject private var app: AppModel

    @Binding var question: String
    @Binding var mode: ControlMode

    let onStart: () -> Void
    let onOpenHistory: () -> Void
    let onOpenSettings: () -> Void

    @FocusState private var questionFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            topBar

            Text("圣杯")
                .font(.system(size: 34, weight: .bold))
                .tracking(3)
                .foregroundStyle(PopupTheme.ink)
                .padding(.top, 8)

            Text("可以，就现在。")
                .font(.system(size: 15))
                .foregroundStyle(PopupTheme.ink2)
                .padding(.top, 4)

            CupRingView(angles: [0, 0], faces: [nil, nil])
                .padding(.top, 10)

            TextField("想问什么？可以留空", text: $question)
                .font(.system(size: 14))
                .multilineTextAlignment(.center)
                .foregroundStyle(PopupTheme.ink)
                .padding(.vertical, 12)
                .padding(.horizontal, 14)
                .background(
                    PopupTheme.field,
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                )
                .focused($questionFocused)
                .onChange(of: question) { _, newValue in
                    if newValue.count > HomeViewModel.maxLength {
                        question = String(newValue.prefix(HomeViewModel.maxLength))
                    }
                }
                .padding(.top, 14)

            modeBar
                .padding(.top, 12)

            Button("现在开始") {
                questionFocused = false
                onStart()
            }
            .buttonStyle(PopupPrimaryButtonStyle())
            .padding(.top, 14)
            .accessibilityIdentifier("popup.startButton")

            Text("转动 AirPods 连续掷两次虚拟筊杯 · 仅供娱乐")
                .font(.system(size: 11.5))
                .foregroundStyle(PopupTheme.ink3)
                .padding(.top, 12)
        }
    }

    private var topBar: some View {
        HStack {
            PopupIconButton(
                systemName: "clock.arrow.circlepath",
                label: "历史记录",
                action: onOpenHistory
            )
            Spacer(minLength: 0)
            PopupIconButton(
                systemName: "gearshape",
                label: "设置",
                action: onOpenSettings
            )
        }
    }

    private var modeBar: some View {
        HStack(spacing: 6) {
            ForEach(ControlMode.allCases) { item in
                Button {
                    mode = item
                    app.settings.preferredMode = item
                } label: {
                    Text(item.title)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(mode == item ? PopupTheme.card : PopupTheme.ink2)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(
                            mode == item ? PopupTheme.ink : Color.clear,
                            in: Capsule()
                        )
                        .overlay(
                            Capsule().strokeBorder(
                                mode == item ? Color.clear : PopupTheme.hair,
                                lineWidth: 1
                            )
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("输入方式：\(item.title)")
            }
        }
    }
}
