import SwiftUI

/// 设置页：切换输入方式、查看 / 清除校准、触觉 / 音效 / 减少动画、清除历史、说明。
@MainActor
struct SettingsView: View {
    @EnvironmentObject private var app: AppModel
    @State private var showClearHistoryConfirm = false
    @State private var showClearCalibrationConfirm = false

    private var settings: SettingsViewModel { app.settings }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                section("输入方式") { modeRows }
                section("动作校准") { calibrationSection }
                section("杯子材质") { finishSection }
                section("声音与动效") { feedbackSection }
                section("弹窗") { popupSection }
                section("数据与隐私") { dataSection }
                section("关于") { aboutSection }
            }
            .padding(.horizontal, Theme.pagePadding)
            .padding(.top, 6)
            .padding(.bottom, 30)
        }
        .pageBackground()
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("清空全部历史记录？", isPresented: $showClearHistoryConfirm, titleVisibility: .visible) {
            Button("清空全部", role: .destructive) {
                app.historyStore.clear()
            }
            Button("取消", role: .cancel) { }
        } message: {
            Text("清空后无法恢复。")
        }
        .confirmationDialog("清除全部校准数据？", isPresented: $showClearCalibrationConfirm, titleVisibility: .visible) {
            Button("全部清除", role: .destructive) {
                app.calibrationStore.removeAll()
            }
            Button("取消", role: .cancel) { }
        } message: {
            Text("下次使用 AirPods 或 iPhone 动作模式时，需要重新校准。")
        }
    }

    // MARK: - 分区容器

    @ViewBuilder
    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
                .padding(.leading, 4)
            VStack(alignment: .leading, spacing: 0) {
                content()
            }
            .cardStyle(padding: 16)
        }
    }

    // MARK: - 输入方式

    @ViewBuilder
    private var modeRows: some View {
        ForEach(ControlMode.allCases) { mode in
            Button {
                settings.preferredMode = mode
            } label: {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: mode.iconName)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 26, height: 24)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(mode.title)
                            .font(.system(.body, weight: .semibold))
                            .foregroundStyle(Theme.textPrimary)
                        Text(mode.subtitle)
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 6)

                    Image(systemName: settings.preferredMode == mode ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(settings.preferredMode == mode ? Theme.accent : Theme.stroke)
                        .padding(.top, 2)
                }
                .padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(mode.title)，\(settings.preferredMode == mode ? "已选择" : "未选择")")

            if mode != ControlMode.allCases.last {
                Rectangle()
                    .fill(Theme.divider)
                    .frame(height: 1)
            }
        }
    }

    // MARK: - 校准

    @ViewBuilder
    private var calibrationSection: some View {
        ForEach([ControlMode.airpods, ControlMode.phone]) { mode in
            let saved = app.calibrationStore.hasCalibration(for: mode)
            HStack(spacing: 10) {
                Image(systemName: saved ? "checkmark.circle.fill" : "circle.dashed")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(saved ? Theme.positive : Theme.textTertiary)
                    .frame(width: 24)

                VStack(alignment: .leading, spacing: 2) {
                    Text(mode.title)
                        .font(.system(.body, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Text(saved ? "已保存动作基准" : "尚未校准")
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                }

                Spacer(minLength: 6)

                if saved {
                    Button("清除") {
                        app.calibrationStore.remove(for: mode)
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .buttonStyle(.plain)
                    .padding(.vertical, 6)
                    .padding(.horizontal, 4)
                    .accessibilityLabel("清除\(mode.title)的校准")
                }
            }
            .padding(.vertical, 10)

            Rectangle()
                .fill(Theme.divider)
                .frame(height: 1)
        }

        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("默认佩戴侧")
                    .font(.system(.body, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text("仅作为下次校准时的初始选项")
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer(minLength: 8)
            Picker(
                "默认佩戴侧",
                selection: binding(\.wearSide)
            ) {
                ForEach(WearSide.allCases) { side in
                    Text(side.title).tag(side)
                }
            }
            .pickerStyle(.menu)
            .tint(Theme.accent)
        }
        .padding(.vertical, 10)

        Text("左右耳机坐标轴方向可能不同。如果屏幕翻转方向与你的动作相反，请在重新校准时切换佩戴侧或打开「反转翻转方向」。")
            .font(.caption)
            .foregroundStyle(Theme.textTertiary)
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 8)

        if app.calibrationStore.hasCalibration(for: .airpods) || app.calibrationStore.hasCalibration(for: .phone) {
            Button {
                showClearCalibrationConfirm = true
            } label: {
                Text("清除全部校准")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 10)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - 杯子材质

    @ViewBuilder
    private var finishSection: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("杯子材质")
                    .font(.system(.body, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text("默认灰白，可换成原木、朱红漆或白瓷")
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer(minLength: 8)
            Picker("杯子材质", selection: binding(\.cupFinish)) {
                ForEach(CupFinish.allCases) { finish in
                    Text(finish.title).tag(finish)
                }
            }
            .pickerStyle(.menu)
            .tint(Theme.accent)
        }
        .padding(.vertical, 10)
    }

    // MARK: - 声音与动效

    @ViewBuilder
    private var feedbackSection: some View {
        toggleRow(
            title: "触觉反馈",
            subtitle: "翻转开始、落定与结果揭晓时给出轻震动",
            isOn: binding(\.hapticsEnabled)
        )
        divider

        toggleRow(
            title: "音效",
            subtitle: "落定与揭晓时播放很轻的提示音",
            isOn: binding(\.soundEnabled)
        )
        divider

        toggleRow(
            title: "减少动画",
            subtitle: "关闭翻转与弹窗的弹性动画，仍保留必要的状态变化",
            isOn: binding(\.reduceMotion)
        )
    }

    private var popupSection: some View {
        toggleRow(
            title: "AirPods 连上时自动弹出",
            subtitle: "App 运行时检测到支持运动数据的 AirPods 连上，卡片会从底部升起来；iOS 不允许打开耳机盒就从后台唤醒 App",
            isOn: binding(\.autoPresentOnConnect)
        )
    }

    private func toggleRow(title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(.body, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .tint(Theme.accent)
        .padding(.vertical, 10)
    }

    // MARK: - 数据与隐私

    @ViewBuilder
    private var dataSection: some View {
        let count = app.historyStore.records.count
        Button {
            showClearHistoryConfirm = true
        } label: {
            HStack(spacing: 10) {
                Text("清除历史记录")
                    .font(.system(.body, weight: .semibold))
                    .foregroundStyle(count == 0 ? Theme.textTertiary : Theme.accent)
                Spacer(minLength: 8)
                Text("\(count) 条")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(Theme.textTertiary)
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(count == 0)

        divider

        Text("问题、结果和历史记录只保存在这台 iPhone 上。本应用不联网、不登录、不上传数据，也不申请麦克风权限；运动数据只在内存中用于当次判定。")
            .font(.caption)
            .foregroundStyle(Theme.textSecondary)
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 10)
    }

    // MARK: - 关于

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Circle()
                    .fill(Theme.accent)
                    .frame(width: 8, height: 8)
                Text("圣杯 1.0")
                    .font(.system(.subheadline, design: .serif, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
            }

            aboutParagraph("一次完整掷筊由两只虚拟杯的朝向决定：一平一凸为圣杯，两平为笑杯，两凸为阴杯。")

            aboutParagraph("第一版由单只 AirPods（或 iPhone）的动作连续驱动两次虚拟掷杯，每次落定对应一只虚拟杯。它不识别左右耳各自的朝向，也不做声学回声识别，不会读取麦克风。")

            aboutParagraph("屏幕里的筊杯是动作驱动的虚拟动画，结果不代表真实物理落地；本应用仅供娱乐与民俗体验，不构成任何预测或决策建议。")
        }
        .padding(.vertical, 2)
    }

    private func aboutParagraph(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(Theme.textSecondary)
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - 工具

    private var divider: some View {
        Rectangle()
            .fill(Theme.divider)
            .frame(height: 1)
    }

    private func binding<T>(_ keyPath: ReferenceWritableKeyPath<SettingsViewModel, T>) -> Binding<T> {
        Binding(
            get: { app.settings[keyPath: keyPath] },
            set: { app.settings[keyPath: keyPath] = $0 }
        )
    }
}
