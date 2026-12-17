import SwiftUI
import Foundation

/// 弹窗内的掷筊流程：连接检查 → （必要时）校准 → 两次翻转 → 结果。
/// 全部内容都在同一张弹窗卡片里切换，不做整屏页面跳转。
@MainActor
struct PopupSessionView: View {
    let mode: ControlMode
    let question: String
    let app: AppModel
    let onChangeMode: (ControlMode) -> Void
    let onExit: () -> Void
    let onOpenHistory: () -> Void
    let onOpenSettings: () -> Void

    @StateObject private var vm: ThrowFlowViewModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var showDebug = false
    @State private var isCalibrating = false

    init(
        mode: ControlMode,
        question: String,
        app: AppModel,
        onChangeMode: @escaping (ControlMode) -> Void,
        onExit: @escaping () -> Void,
        onOpenHistory: @escaping () -> Void,
        onOpenSettings: @escaping () -> Void
    ) {
        self.mode = mode
        self.question = question
        self.app = app
        self.onChangeMode = onChangeMode
        self.onExit = onExit
        self.onOpenHistory = onOpenHistory
        self.onOpenSettings = onOpenSettings
        _vm = StateObject(wrappedValue: ThrowFlowViewModel(app: app, mode: mode, question: question))
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            content
        }
        .task { vm.begin() }
        .onDisappear { vm.end() }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                vm.appBecameActive()
            case .inactive, .background:
                vm.appMovedToBackground()
            @unknown default:
                break
            }
        }
        .sheet(isPresented: $showDebug) {
            NavigationStack { DebugMotionView(vm: vm) }
        }
    }

    // MARK: - 顶部

    private var topBar: some View {
        HStack {
            PopupIconButton(
                systemName: "clock.arrow.circlepath",
                label: "历史记录",
                action: onOpenHistory
            )
            Spacer(minLength: 0)
            PopupIconButton(
                systemName: "waveform.path.ecg",
                label: "调试面板",
                action: { showDebug = true }
            )
            PopupIconButton(
                systemName: "gearshape",
                label: "设置",
                action: onOpenSettings
            )
        }
    }

    // MARK: - 内容切换

    @ViewBuilder
    private var content: some View {
        if vm.showResult, let result = vm.result {
            PopupResultView(
                result: result,
                question: vm.question,
                source: vm.lastSource,
                firstFace: vm.cups.first ?? nil,
                secondFace: vm.cups.count > 1 ? vm.cups[1] : nil,
                onAgain: { vm.resetThrow() },
                onHome: onExit
            )
        } else if isCalibrating || vm.phase == .needsCalibration {
            PopupCalibrationView(
                mode: mode,
                defaultWearSide: app.settings.wearSide,
                store: app.calibrationStore,
                onSaved: {
                    isCalibrating = false
                    vm.didDismissCalibration()
                },
                onCancel: {
                    isCalibrating = false
                    if app.calibrationStore.calibration(for: mode) == nil {
                        onExit()
                    } else {
                        vm.didDismissCalibration()
                    }
                }
            )
        } else {
            switch vm.phase {
            case .idle, .checking:
                checkingContent
            default:
                throwingContent
            }
        }
    }

    // MARK: - 正在连接

    private var checkingContent: some View {
        VStack(spacing: 0) {
            Text("正在连接")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(PopupTheme.ink)
                .padding(.top, 16)

            Text(mode.title)
                .font(.system(size: 15))
                .foregroundStyle(PopupTheme.ink2)
                .padding(.top, 4)

            CupRingView(angles: [0, 0], faces: [nil, nil])
                .padding(.top, 10)

            ProgressView()
                .tint(PopupTheme.blue)
                .padding(.top, 4)

            Text(vm.statusMessage.isEmpty ? "正在读取运动数据…" : vm.statusMessage)
                .font(.system(size: 13.5))
                .foregroundStyle(PopupTheme.ink2)
                .multilineTextAlignment(.center)
                .padding(.top, 10)

            Text("首次使用会弹出「运动与健身」权限，请点允许。")
                .font(.system(size: 11.5))
                .foregroundStyle(PopupTheme.ink3)
                .padding(.top, 10)
        }
    }

    // MARK: - 掷杯

    private var throwingContent: some View {
        VStack(spacing: 0) {
            Text(stageTitle)
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(PopupTheme.ink)
                .padding(.top, 16)

            Text(questionLine)
                .font(.system(size: 15))
                .foregroundStyle(PopupTheme.ink2)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .padding(.top, 4)

            CupRingView(angles: cupAngles, faces: vm.cups)
                .padding(.top, 10)

            if vm.phase.isPaused {
                pausedBody
            } else if mode == .simulated {
                simulatedBody
            } else {
                motionBody
            }

            controlsRow
                .padding(.top, 12)
        }
    }

    private var stageTitle: String {
        vm.phase == .finished ? "两掷已定" : vm.stage.title
    }

    private var questionLine: String {
        vm.question.isEmpty ? "未填写问题" : "「\(vm.question)」"
    }

    /// 已落定的杯子按朝向固定角度；当前这一掷用实时翻转角驱动；未轮到的保持平面朝上。
    private var cupAngles: [Double] {
        (0..<2).map { index in
            if let face = vm.cups[index] {
                return face == .convex ? 180 : 0
            }
            return index == vm.currentCupIndex ? vm.liveFlipDegrees : 0
        }
    }

    private var pausedBody: some View {
        VStack(spacing: 0) {
            PopupPill(text: "已暂停", kind: .seal)

            Text(vm.phase.pausedReason ?? "传感器中断")
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(PopupTheme.ink)
                .multilineTextAlignment(.center)
                .padding(.top, 10)

            Text("未完成的动作不计入结果，也不会悄悄改成随机数。")
                .font(.system(size: 11.5))
                .foregroundStyle(PopupTheme.ink3)
                .padding(.top, 8)

            Button("重新检测") { vm.retry() }
                .buttonStyle(PopupPrimaryButtonStyle())
                .padding(.top, 14)

            HStack(spacing: 8) {
                ForEach(fallbackModes) { item in
                    Button(item == .simulated ? "按钮模拟" : "改用 \(item.title)") {
                        onChangeMode(item)
                    }
                    .buttonStyle(PopupGhostButtonStyle())
                }
            }
            .padding(.top, 10)
        }
    }

    private var fallbackModes: [ControlMode] {
        mode == .phone ? [.airpods, .simulated] : [.phone, .simulated]
    }

    private var simulatedBody: some View {
        VStack(spacing: 0) {
            PopupPill(text: "模拟模式 · 随机结果", kind: .warn)

            Text(vm.statusMessage.isEmpty ? "点下面的按钮生成一次随机结果" : vm.statusMessage)
                .font(.system(size: 13.5))
                .foregroundStyle(PopupTheme.ink2)
                .multilineTextAlignment(.center)
                .padding(.top, 10)

            Button("模拟掷一次") { vm.simulateThrow() }
                .buttonStyle(PopupPrimaryButtonStyle())
                .disabled(!vm.canSimulate)
                .padding(.top, 14)
                .accessibilityIdentifier("popup.simulateButton")

            Text("模拟模式不读取任何传感器，结果由随机数生成。")
                .font(.system(size: 11.5))
                .foregroundStyle(PopupTheme.ink3)
                .padding(.top, 10)
        }
    }

    private var motionBody: some View {
        VStack(spacing: 0) {
            PopupPill(text: mode.title, kind: .blue)

            Text(vm.statusMessage.isEmpty ? "把设备像翻书一样翻转半圈，再停稳" : vm.statusMessage)
                .font(.system(size: 13.5))
                .foregroundStyle(PopupTheme.ink2)
                .multilineTextAlignment(.center)
                .padding(.top, 10)

            ProgressView(value: min(max(vm.settleProgress, 0), 1))
                .tint(PopupTheme.blue)
                .padding(.top, 10)

            HStack(spacing: 14) {
                readout("翻转", "\(Int(vm.liveFlipDegrees.rounded()))°")
                readout("动作强度", String(format: "%.2f", vm.liveEnergy))
                readout("停稳", "\(Int((vm.settleProgress * 100).rounded()))%")
            }
            .padding(.top, 8)
        }
    }

    private func readout(_ title: String, _ value: String) -> some View {
        HStack(spacing: 4) {
            Text(title)
                .font(.system(size: 12))
                .foregroundStyle(PopupTheme.ink3)
            Text(value)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(PopupTheme.ink)
                .monospacedDigit()
        }
    }

    private var controlsRow: some View {
        HStack(spacing: 8) {
            Button("重新校准") {
                vm.prepareForCalibration()
                isCalibrating = true
            }
            .buttonStyle(PopupGhostButtonStyle())
            .disabled(!mode.isMotionDriven)

            Button("重新掷") { vm.resetThrow() }
                .buttonStyle(PopupGhostButtonStyle())

            Button("结束") { onExit() }
                .buttonStyle(PopupGhostButtonStyle())
        }
    }
}
