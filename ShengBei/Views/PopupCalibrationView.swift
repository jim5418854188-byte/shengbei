import SwiftUI

/// 弹窗内的校准内容：静止 1.2 秒采集基准方向，可重新采集，可设置佩戴侧 / 反转方向。
/// 不再是单独的一页，而是直接显示在同一张弹窗卡片里。
@MainActor
struct PopupCalibrationView: View {
    let mode: ControlMode
    let store: CalibrationStore
    let onSaved: () -> Void
    let onCancel: () -> Void

    @StateObject private var vm: CalibrationViewModel

    init(
        mode: ControlMode,
        defaultWearSide: WearSide,
        store: CalibrationStore,
        onSaved: @escaping () -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.mode = mode
        self.store = store
        self.onSaved = onSaved
        self.onCancel = onCancel
        _vm = StateObject(wrappedValue: CalibrationViewModel(mode: mode, defaultWearSide: defaultWearSide))
    }

    var body: some View {
        VStack(spacing: 0) {
            Text("校准")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(PopupTheme.ink)
                .padding(.top, 16)

            Text(mode == .phone ? "把 iPhone 平放在桌上" : "把 AirPods 平面朝上拿稳")
                .font(.system(size: 15))
                .foregroundStyle(PopupTheme.ink2)
                .padding(.top, 4)

            CupRingView(angles: [0, 0], faces: [nil, nil])
                .padding(.top, 10)

            if vm.captured != nil {
                capturedContent
            } else {
                listeningContent
            }
        }
        .onAppear { vm.start() }
        .onDisappear { vm.stop() }
    }

    // MARK: - 采集中

    private var listeningContent: some View {
        VStack(spacing: 0) {
            PopupPill(
                text: vm.isStable ? "采集中 \(Int((vm.progress * 100).rounded()))%" : "检测到移动",
                kind: vm.isStable ? .blue : .warn
            )

            ProgressView(value: min(max(vm.progress, 0), 1))
                .tint(PopupTheme.blue)
                .padding(.top, 10)

            Text(vm.statusText.isEmpty ? "保持静止约 1.2 秒" : vm.statusText)
                .font(.system(size: 13.5))
                .foregroundStyle(PopupTheme.ink2)
                .padding(.top, 10)

            Button("取消", action: onCancel)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(PopupTheme.ink2)
                .padding(.top, 12)
        }
    }

    // MARK: - 已采集

    private var capturedContent: some View {
        VStack(spacing: 0) {
            PopupPill(text: "已采集基准", kind: .ok)

            Text("基准方向已记录，可以开始掷筊。")
                .font(.system(size: 13.5))
                .foregroundStyle(PopupTheme.ink2)
                .padding(.top, 10)

            Text("如果翻转后杯子朝向与实际相反，可在这里纠正：")
                .font(.system(size: 11.5))
                .foregroundStyle(PopupTheme.ink3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 12)

            HStack(spacing: 6) {
                optionButton("左耳", isOn: vm.wearSide == .left) { vm.setWearSide(.left) }
                optionButton("右耳", isOn: vm.wearSide == .right) { vm.setWearSide(.right) }
                optionButton("反转方向", isOn: vm.invertAxis) { vm.setInvertAxis(!vm.invertAxis) }
            }
            .padding(.top, 8)

            Button("保存并开始") {
                if let calibration = vm.captured {
                    store.save(calibration, for: mode)
                    onSaved()
                }
            }
            .buttonStyle(PopupPrimaryButtonStyle())
            .disabled(vm.captured == nil)
            .padding(.top, 14)
            .accessibilityIdentifier("popup.calibrationSaveButton")

            Button("重新采集") { vm.recapture() }
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(PopupTheme.ink2)
                .padding(.top, 10)
        }
    }

    private func optionButton(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(isOn ? PopupTheme.card : PopupTheme.ink2)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(isOn ? PopupTheme.ink : Color.clear, in: Capsule())
                .overlay(
                    Capsule().strokeBorder(isOn ? Color.clear : PopupTheme.hair, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}
