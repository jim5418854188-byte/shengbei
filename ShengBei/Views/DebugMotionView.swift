import SwiftUI
import Foundation
import simd

/// 开发者调试视图：显示关键传感器原始值、分析器状态、校准基准与最近一次判定依据。
/// 仅在本机显示，不上传。
@MainActor
struct DebugMotionView: View {
    @ObservedObject var vm: ThrowFlowViewModel
    @EnvironmentObject private var app: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if !vm.mode.isMotionDriven {
                    noteCard("当前为按钮模拟模式：不读取传感器，下面的传感器数值为空。结果由随机数生成并在界面标注。")
                }

                section("流程状态") {
                    row("输入方式", vm.mode.title)
                    row("流程阶段", phaseText)
                    row("分析器状态", vm.analyzerPhaseText)
                    row("当前掷", vm.phase == .finished ? "已结束" : "\(vm.stage.title)（第 \(vm.currentCupIndex + 1) 杯）")
                    row("已收样本", "\(vm.sampleCount)")
                }

                section("实时传感器（设备坐标系）") {
                    if let sample = vm.latestSample {
                        row("时间戳", String(format: "%.3f s", sample.timestamp))
                        row("重力 gravity", vectorText(sample.gravity))
                        row("用户加速度 userAcceleration", vectorText(sample.userAcceleration))
                        row("角速度 rotationRate", vectorText(sample.rotationRate))
                        row("四元数 quaternion", quaternionText(sample.quaternion))
                        row("角速度模长", String(format: "%.3f rad/s", sample.angularSpeed))
                        row("加速度模长", String(format: "%.3f g", sample.accelerationMagnitude))
                    } else {
                        row("实时采样", "暂无")
                    }
                }

                section("动作分析") {
                    row("实时翻转角", String(format: "%.1f°", vm.liveFlipDegrees))
                    row("动作强度", String(format: "%.2f", vm.liveEnergy))
                    row("停稳确认进度", String(format: "%.2f", vm.settleProgress))
                    row("累计翻转角（积分）", String(format: "%.1f°", vm.accumulatedFlipDegrees))
                    row("停稳后额外确认", "0.70 s")
                }

                section("校准基准") {
                    if let calibration = app.calibrationStore.calibration(for: vm.mode) {
                        row("基准重力", String(
                            format: "x %.3f  y %.3f  z %.3f",
                            calibration.baselineGravityX,
                            calibration.baselineGravityY,
                            calibration.baselineGravityZ
                        ))
                        row("翻转轴（含符号）", vectorText(calibration.effectiveAxis))
                        row("佩戴侧", calibration.wearSide.title)
                        row("手动反转", calibration.invertedAxis ? "是" : "否")
                        row("校准时间", calibration.createdAt.formatted(date: .abbreviated, time: .shortened))
                    } else {
                        row("校准", "尚未校准")
                    }
                }

                section("最近一次判定") {
                    Text(vm.lastDecisionSummary)
                        .font(.caption.monospaced())
                        .foregroundStyle(Theme.textSecondary)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                noteCard("说明：本页数值来自 Core Motion 公开字段（attitude / rotationRate / gravity / userAcceleration）。判定依据末态重力方向与累计翻转角，只是动作驱动的虚拟掷杯，不代表真实物理落地朝向。")
            }
            .padding(.horizontal, Theme.pagePadding)
            .padding(.vertical, 12)
        }
        .pageBackground()
    }

    // MARK: - 工具

    private var phaseText: String {
        switch vm.phase {
        case .idle: return "idle"
        case .checking: return "checking"
        case .needsCalibration: return "needsCalibration"
        case .ready: return "ready"
        case .detecting: return "detecting"
        case .settling: return "settling"
        case .paused: return "paused"
        case .finished: return "finished"
        }
    }

    private func vectorText(_ v: SIMD3<Double>) -> String {
        String(format: "x %+.3f  y %+.3f  z %+.3f", v.x, v.y, v.z)
    }

    private func quaternionText(_ q: SIMD4<Double>) -> String {
        String(format: "x %+.3f  y %+.3f  z %+.3f  w %+.3f", q.x, q.y, q.z, q.w)
    }

    @ViewBuilder
    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
                .padding(.leading, 4)
            VStack(alignment: .leading, spacing: 8) {
                content()
            }
            .cardStyle(padding: 14)
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Theme.textTertiary)
            Text(value)
                .font(.caption.monospacedDigit())
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func noteCard(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(Theme.textSecondary)
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
            .cardStyle(padding: 14)
    }
}
