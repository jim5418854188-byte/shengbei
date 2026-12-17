import SwiftUI
import Foundation

/// 根视图：模糊背景上只有一张弹窗卡片。
/// 开始 → 连接检查 → 校准 → 两次掷杯 → 结果，全部在卡片内完成；
/// 历史记录与设置以弹出面板（sheet）形式打开，不改变弹窗结构。
@MainActor
struct RootView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.scenePhase) private var scenePhase

    /// 只用来监听「支持运动数据的 AirPods 连上了」这个系统事件，不启动数据流、不申请权限。
    @StateObject private var headphonePresence = HeadphoneMotionService()
    /// 卡片是否升起。App 打开 / 回到前台 / 耳机连上时自动置 true，从底部弹出来。
    @State private var popupPresented = false

    @State private var started = false
    @State private var mode: ControlMode = .airpods
    @State private var question = ""
    @State private var showSettings = false
    @State private var showHistory = false

    var body: some View {
        ZStack {
            PopupBackdrop()
                .contentShape(Rectangle())
                .onTapGesture { presentPopup() }   // 收起后点背景可以再唤出

            PopupCard {
                if started {
                    PopupSessionView(
                        mode: mode,
                        question: question.trimmingCharacters(in: .whitespacesAndNewlines),
                        app: app,
                        onChangeMode: { newMode in
                            mode = newMode
                            app.settings.preferredMode = newMode
                        },
                        onExit: { started = false },
                        onOpenHistory: { showHistory = true },
                        onOpenSettings: { showSettings = true }
                    )
                    // 切换输入方式时重建会话：新的 ViewModel 会重新做运行时检测。
                    .id(mode)
                } else {
                    PopupIntroView(
                        question: $question,
                        mode: $mode,
                        onStart: { started = true },
                        onOpenHistory: { showHistory = true },
                        onOpenSettings: { showSettings = true }
                    )
                }
            }
            // 一张从底部升起的半屏卡片，而不是整屏 App 首页
            .offset(y: popupPresented ? 0 : 1000)
            .opacity(popupPresented ? 1 : 0)
        }
        // accessibilityReduceMotion 是只读环境值，不能通过 .environment 覆盖；
        // App 内的「减少动效」开关在 presentPopup() 与各流程的延时里直接参与判断。
        .tint(PopupTheme.blue)
        .onAppear {
            mode = app.settings.preferredMode
            headphonePresence.onConnect = { [weak app] in
                Task { @MainActor in
                    guard let app, app.settings.autoPresentOnConnect else { return }
                    presentPopup()
                }
            }
            presentPopup()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { presentPopup() }
        }
        .sheet(isPresented: $showSettings) {
            NavigationStack { SettingsView() }
        }
        .sheet(isPresented: $showHistory) {
            NavigationStack { HistoryView(store: app.historyStore) }
        }
    }

    private func presentPopup() {
        guard !popupPresented else { return }
        let animated = !(systemReduceMotion || app.settings.reduceMotion)
        withAnimation(animated ? .spring(response: 0.46, dampingFraction: 0.82) : nil) {
            popupPresented = true
        }
    }
}
