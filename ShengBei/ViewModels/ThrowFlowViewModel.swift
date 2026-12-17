import Foundation
import Combine

/// 掷筊页的流程阶段。
enum ThrowFlowPhase: Equatable {
    case idle
    /// 正在检查 AirPods 运动数据。
    case checking
    /// 运动模式尚未校准（或正在重新校准）。
    case needsCalibration
    /// 传感器就绪，等待用户翻转。
    case ready
    /// 检测到翻转动作。
    case detecting
    /// 动作已停，正在确认停稳。
    case settling
    /// 已暂停（权限不足、耳机断开、后台、无数据等），附带中文原因。
    case paused(String)
    /// 两次掷杯都已完成，等待 / 正在展示结果弹窗。
    case finished

    var isActiveListening: Bool {
        switch self {
        case .ready, .detecting, .settling:
            return true
        default:
            return false
        }
    }

    var isPaused: Bool {
        if case .paused = self { return true }
        return false
    }

    var pausedReason: String? {
        if case .paused(let reason) = self { return reason }
        return nil
    }
}

/// 掷筊流程的核心 ViewModel：
/// - 负责选择输入方式（AirPods / iPhone / 按钮模拟）并在运行时检查可用性；
/// - 把传感器采样送进纯逻辑的 `TossMotionAnalyzer`；
/// - 维护两只虚拟杯、当前掷、最终结果；
/// - 在离开页面、进入后台、结束时停止传感器；
/// - 只在「按钮模拟」模式下使用随机数。
@MainActor
final class ThrowFlowViewModel: ObservableObject {
    // MARK: - 界面状态

    @Published private(set) var mode: ControlMode
    @Published private(set) var question: String
    @Published private(set) var phase: ThrowFlowPhase = .idle
    @Published private(set) var availability: MotionAvailability = .unknown
    @Published private(set) var isChecking = false
    @Published private(set) var stage: ThrowStage = .first
    /// 两只虚拟杯的已落定朝向；nil 表示尚未落定。
    @Published private(set) var cups: [CupFace?] = [nil, nil]

    // 实时动作反馈（供界面与调试视图使用）
    @Published private(set) var liveFlipDegrees: Double = 0
    @Published private(set) var liveEnergy: Double = 0
    @Published private(set) var settleProgress: Double = 0
    @Published private(set) var accumulatedFlipDegrees: Double = 0
    @Published private(set) var analyzerPhaseText: String = TossPhase.idle.title
    @Published private(set) var sampleCount: Int = 0
    @Published private(set) var latestSample: MotionSample?
    @Published private(set) var lastDecisionSummary: String = "尚无"

    @Published private(set) var statusMessage: String = ""

    // 结果
    @Published private(set) var result: DivinationResult?
    @Published private(set) var completedRecord: HistoryRecord?
    @Published private(set) var lastSource: ControlMode
    @Published var showResult: Bool = false

    // MARK: - 依赖

    private let app: AppModel
    private var settings: SettingsViewModel { app.settings }
    private let headphone: HeadphoneMotionService
    private let phone: PhoneMotionService

    // MARK: - 内部状态

    private var analyzer = TossMotionAnalyzer()
    private var activeSource: ControlMode?
    private var begun = false
    private var pausedByBackground = false
    private var streamGeneration = 0
    private var checkTask: Task<Void, Never>?
    private var revealTask: Task<Void, Never>?
    private var simulateTask: Task<Void, Never>?
    private var watchdogTask: Task<Void, Never>?

    init(app: AppModel, mode: ControlMode, question: String) {
        self.app = app
        self.mode = mode
        self.question = question.trimmingCharacters(in: .whitespacesAndNewlines)
        self.lastSource = mode
        self.headphone = HeadphoneMotionService()
        self.phone = PhoneMotionService()

        headphone.onSample = { [weak self] sample in
            Task { @MainActor in
                self?.handle(sample: sample, source: .airpods)
            }
        }
        headphone.onDisconnect = { [weak self] reason in
            Task { @MainActor in
                self?.handleSensorLoss(reason: reason, source: .airpods)
            }
        }
        phone.onSample = { [weak self] sample in
            Task { @MainActor in
                self?.handle(sample: sample, source: .phone)
            }
        }
    }

    // MARK: - 派生展示属性

    var questionDisplay: String {
        question.isEmpty ? "未填写问题" : question
    }

    var currentCupIndex: Int { stage.cupIndex }

    /// 按钮模拟模式当前是否可以点击「模拟掷一次」。
    var canSimulate: Bool {
        mode == .simulated && phase == .ready && cups[stage.cupIndex] == nil
    }

    /// 当前是否可以切换输入方式 / 重新掷。
    var canResetRound: Bool {
        phase != .checking && phase != .needsCalibration
    }

    /// 实时动作状态标题。
    var liveStatusTitle: String {
        switch phase {
        case .idle: return "尚未开始"
        case .checking: return "正在检查 AirPods 运动数据…"
        case .needsCalibration: return "等待校准"
        case .ready:
            return mode == .simulated ? "模拟模式待命" : "传感器已就绪 · 等待翻转"
        case .detecting:
            return mode == .simulated ? "正在生成模拟结果…" : "检测到动作 · 继续翻转"
        case .settling: return "正在确认停稳…"
        case .paused: return "已暂停"
        case .finished: return "两掷已定"
        }
    }

    // MARK: - 生命周期

    /// 进入掷筊页时调用一次。
    func begin() {
        guard !begun else { return }
        begun = true
        pausedByBackground = false
        stopSensors()
        revealTask?.cancel()
        simulateTask?.cancel()
        resetCupsState()
        app.haptics.prepare()

        switch mode {
        case .simulated:
            analysisNothing()
            phase = .ready
            statusMessage = "模拟模式：点击「模拟掷一次」生成结果（随机，不读取传感器）"
        case .phone:
            startPhoneMode()
        case .airpods:
            startAirpodsCheck()
        }
    }

    /// 离开掷筊页 / 用户结束掷筊时调用：停止全部传感器与任务。
    func end() {
        begun = false
        pausedByBackground = false
        streamGeneration += 1
        checkTask?.cancel()
        revealTask?.cancel()
        simulateTask?.cancel()
        checkTask = nil
        revealTask = nil
        simulateTask = nil
        isChecking = false
        stopSensors()
        analyzer.resetRuntime()
        if phase != .finished {
            phase = .idle
        }
    }

    /// App 进入后台：停止传感器并暂停当前掷杯。
    func appMovedToBackground() {
        guard mode.isMotionDriven else { return }
        let shouldPause: Bool
        switch phase {
        case .ready, .detecting, .settling, .checking:
            shouldPause = true
        default:
            shouldPause = false
        }
        guard shouldPause else { return }

        pausedByBackground = true
        streamGeneration += 1
        checkTask?.cancel()
        checkTask = nil
        isChecking = false
        stopSensors()
        analyzer.resetRuntime()
        resetLiveFeedback()
        phase = .paused("应用进入后台，已暂停传感器。回到 App 后会自动恢复。")
        statusMessage = "已暂停"
    }

    /// App 回到前台：如果是因为进入后台而暂停，自动恢复传感器。
    func appBecameActive() {
        guard pausedByBackground else { return }
        pausedByBackground = false
        guard mode.isMotionDriven, phase.isPaused else { return }
        if mode == .airpods {
            if availability == .available, app.calibrationStore.calibration(for: .airpods) != nil {
                startAirpodsStream()
            } else {
                startAirpodsCheck()
            }
        } else {
            startPhoneMode()
        }
    }

    // MARK: - 启动各模式

    private func startAirpodsCheck() {
        guard mode == .airpods else { return }
        stopSensors()
        streamGeneration += 1
        let generation = streamGeneration
        checkTask?.cancel()
        analyzer.resetRuntime()
        resetLiveFeedback()
        phase = .checking
        isChecking = true
        statusMessage = "正在检查 AirPods 运动数据与权限…"

        checkTask = Task { [weak self] in
            guard let self else { return }
            let state = await self.headphone.probe()
            guard !Task.isCancelled, generation == self.streamGeneration, self.begun else { return }
            self.isChecking = false
            self.availability = state
            switch state {
            case .available:
                if self.app.calibrationStore.calibration(for: .airpods) == nil {
                    self.phase = .needsCalibration
                    self.statusMessage = "已收到 AirPods 运动数据，请先完成动作基准校准"
                } else {
                    self.startAirpodsStream()
                }
            default:
                self.phase = .paused(state.detail)
                self.statusMessage = state.title
            }
        }
    }

    private func startAirpodsStream() {
        guard let calibration = app.calibrationStore.calibration(for: .airpods) else {
            phase = .needsCalibration
            statusMessage = "请先完成 AirPods 动作基准校准"
            return
        }
        activeSource = .airpods
        analyzer.arm(with: calibration)
        resetLiveFeedback()
        headphone.start()

        switch headphone.availability {
        case .permissionDenied, .restricted, .unsupported, .noData, .failed:
            let state = headphone.availability
            stopSensors()
            phase = .paused(state.detail)
            statusMessage = state.title
            return
        default:
            break
        }
        phase = .ready
        statusMessage = readyHint()
        app.haptics.prepare()

        // 看门狗：如果 2.5 秒内一帧数据都没来（例如耳机刚断开但系统尚未回调），如实暂停。
        watchdogTask?.cancel()
        watchdogTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            guard !Task.isCancelled, let self else { return }
            guard self.activeSource == .airpods, self.phase.isActiveListening, self.latestSample == nil else { return }
            self.stopSensors()
            self.analyzer.resetRuntime()
            self.resetLiveFeedback()
            self.phase = .paused("没有收到 AirPods 运动数据。请确认 AirPods 仍与这台 iPhone 连接并在使用中，然后重新检测；也可以改用 iPhone 陀螺仪或按钮模拟。")
            self.statusMessage = "AirPods 无数据"
        }
    }

    private func startPhoneMode() {
        guard mode == .phone else { return }
        if !phone.isAvailable {
            availability = .unsupported
            phase = .paused("此设备没有可用的运动传感器（模拟器常见）。请改用按钮模拟。")
            statusMessage = "iPhone 陀螺仪不可用"
            return
        }
        availability = .available
        if app.calibrationStore.calibration(for: .phone) == nil {
            phase = .needsCalibration
            statusMessage = "请先完成 iPhone 姿态校准"
        } else {
            startPhoneStream()
        }
    }

    private func startPhoneStream() {
        guard let calibration = app.calibrationStore.calibration(for: .phone) else {
            phase = .needsCalibration
            statusMessage = "请先完成 iPhone 姿态校准"
            return
        }
        guard phone.isAvailable else {
            phase = .paused("此设备没有可用的运动传感器（模拟器常见）。请改用按钮模拟。")
            statusMessage = "iPhone 陀螺仪不可用"
            return
        }

        activeSource = .phone
        analyzer.arm(with: calibration)
        resetLiveFeedback()
        phone.start()
        phase = .ready
        statusMessage = readyHint()
        app.haptics.prepare()

        // 真实数据看门狗：启动后 2.5 秒仍未收到任何一帧，则如实暂停并解释。
        watchdogTask?.cancel()
        watchdogTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            guard !Task.isCancelled, let self else { return }
            guard self.activeSource == .phone, self.phase.isActiveListening, self.latestSample == nil else { return }
            self.stopSensors()
            self.analyzer.resetRuntime()
            self.resetLiveFeedback()
            self.phase = .paused("没有收到 iPhone 运动数据。请确认设备有运动传感器，并检查 设置 → 隐私与安全性 → 运动与健身 权限。")
            self.statusMessage = "iPhone 陀螺仪无数据"
        }
    }

    private func readyHint() -> String {
        let device = mode == .airpods ? "AirPods" : "iPhone"
        switch stage {
        case .first:
            return "把 \(device) 从平面朝上像翻书一样翻转半圈，再保持不动约 0.7 秒，第 1 只筊杯就会落定。"
        case .second:
            return "第一杯已落定。请再翻转一次 \(device) 并停稳，揭晓两杯组合。"
        }
    }

    // MARK: - 传感器采样处理

    private func handle(sample: MotionSample, source: ControlMode) {
        guard source == mode, activeSource == source else { return }
        guard phase.isActiveListening else { return }

        let outcome = analyzer.process(sample, source: source)
        latestSample = sample
        sampleCount = source == .airpods ? headphone.sampleCount : phone.sampleCount
        syncLiveFromAnalyzer()

        switch outcome {
        case .noChange:
            // 把分析器的 detecting / settling 阶段同步到界面。
            switch analyzer.phase {
            case .detecting:
                if phase == .settling { phase = .detecting }
            case .settling:
                if phase == .detecting { phase = .settling }
            default:
                break
            }
        case .started:
            phase = .detecting
            statusMessage = mode == .simulated ? "正在生成模拟结果…" : "检测到翻转动作，停稳后落定…"
            app.haptics.throwStarted(enabled: settings.hapticsEnabled)
        case .resolved(let decision):
            handleResolved(decision)
        case .discarded(let message):
            phase = .ready
            statusMessage = message
            app.haptics.warning(enabled: settings.hapticsEnabled)
        }
    }

    /// 模拟模式下，不读取传感器，也不会走这里（由 `simulateThrow` 直接生成结果）。
    private func handleResolved(_ decision: TossDecision) {
        guard phase.isActiveListening else { return }
        let index = stage.cupIndex
        guard index < cups.count, cups[index] == nil else { return }

        lastSource = decision.source
        lastDecisionSummary = "\(decision.face.title) · 置信度 \(decision.confidenceText) · \(decision.reason)"
        cups[index] = decision.face
        liveEnergy = 0
        settleProgress = 0

        app.haptics.cupSettled(enabled: settings.hapticsEnabled)
        app.sound.playCupSettled(enabled: settings.soundEnabled)

        if stage == .first {
            stage = .second
            phase = .ready
            analyzer.rearmForNextThrow()
            resetLiveFeedback()
            statusMessage = "第一掷落定：\(decision.face.title)。请进行第二掷。"
            return
        }

        guard let firstFace = cups[0] else { return }
        let resolved = DivinationRules.judge(cupA: firstFace, cupB: decision.face)
        result = resolved
        phase = .finished
        statusMessage = "两掷已定：\(firstFace.title) · \(decision.face.title)。正在揭晓…"

        // 两杯都落定后不再需要传感器，立即停止。
        stopSensors()

        revealTask?.cancel()
        let delay: UInt64 = settings.reduceMotion ? 350_000_000 : 1_100_000_000
        revealTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: delay)
            guard !Task.isCancelled, let self else { return }
            self.finishSession(result: resolved, firstFace: firstFace, secondFace: decision.face)
        }
    }

    private func finishSession(result: DivinationResult, firstFace: CupFace, secondFace: CupFace) {
        guard phase == .finished, !showResult else { return }
        let record = app.historyStore.add(
            question: question,
            firstFace: firstFace,
            secondFace: secondFace,
            source: lastSource
        )
        completedRecord = record
        showResult = true
        app.haptics.result(enabled: settings.hapticsEnabled)
        app.sound.playResult(enabled: settings.soundEnabled)
    }

    /// AirPods 断开 / 数据流错误：暂停当前掷杯并解释，不会悄悄改用随机数。
    private func handleSensorLoss(reason: String, source: ControlMode) {
        guard source == mode, activeSource == source else { return }
        guard phase.isActiveListening else { return }
        streamGeneration += 1
        stopSensors()
        analyzer.resetRuntime()
        resetLiveFeedback()
        phase = .paused("\(reason)。当前这一掷已暂停，未完成的动作不计入结果。")
        statusMessage = "AirPods 运动数据中断"
        app.haptics.warning(enabled: settings.hapticsEnabled)
    }

    // MARK: - 按钮模拟

    /// 仅模拟模式可用：随机生成一次结果，并明确标注来源为「按钮模拟」。
    func simulateThrow() {
        guard mode == .simulated, phase == .ready else { return }
        let index = stage.cupIndex
        guard index < cups.count, cups[index] == nil else { return }

        phase = .detecting
        statusMessage = "模拟模式：正在生成随机结果…"
        app.haptics.throwStarted(enabled: settings.hapticsEnabled)

        simulateTask?.cancel()
        let delay: UInt64 = settings.reduceMotion ? 60_000_000 : 480_000_000
        simulateTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: delay)
            guard !Task.isCancelled, let self else { return }
            guard let face = CupFace.allCases.randomElement() else { return }
            self.handleResolved(TossDecision.simulated(face: face))
        }
    }

    // MARK: - 暂停后的恢复

    /// 用户点击「重新检测」。
    func retry() {
        guard phase.isPaused else { return }
        pausedByBackground = false
        stopSensors()
        switch mode {
        case .airpods:
            if availability == .available, app.calibrationStore.calibration(for: .airpods) != nil {
                startAirpodsStream()
            } else {
                startAirpodsCheck()
            }
        case .phone:
            startPhoneMode()
        case .simulated:
            phase = .ready
            statusMessage = "模拟模式：点击「模拟掷一次」生成结果（随机，不读取传感器）"
        }
    }

    // MARK: - 校准

    /// 打开校准页前调用：先停止当前传感器与检测。
    func prepareForCalibration() {
        guard mode.isMotionDriven else { return }
        streamGeneration += 1
        checkTask?.cancel()
        checkTask = nil
        isChecking = false
        stopSensors()
        analyzer.resetRuntime()
        resetLiveFeedback()
        phase = .needsCalibration
        statusMessage = "正在校准，完成后会继续当前掷杯进度。"
    }

    /// 校准页关闭后调用（包括下滑关闭）：有校准则重新启动传感器，否则提示需要校准。
    func didDismissCalibration() {
        guard mode.isMotionDriven else { return }
        guard app.calibrationStore.calibration(for: mode) != nil else {
            phase = .needsCalibration
            statusMessage = "尚未完成校准，无法读取动作。"
            return
        }
        switch mode {
        case .airpods:
            startAirpodsStream()
        case .phone:
            startPhoneMode()
        case .simulated:
            break
        }
    }

    // MARK: - 重新掷 / 重置

    /// 清空两只虚拟杯，重新开始一轮（第一掷）。
    func resetThrow() {
        revealTask?.cancel()
        revealTask = nil
        simulateTask?.cancel()
        simulateTask = nil
        showResult = false
        result = nil
        completedRecord = nil
        resetCupsState()
        stopSensors()
        analyzer.resetRuntime()
        resetLiveFeedback()

        switch mode {
        case .simulated:
            phase = .ready
            statusMessage = "模拟模式：点击「模拟掷一次」生成结果（随机，不读取传感器）"
        case .phone:
            startPhoneMode()
        case .airpods:
            if availability == .available, app.calibrationStore.calibration(for: .airpods) != nil {
                startAirpodsStream()
            } else {
                startAirpodsCheck()
            }
        }
    }

    // MARK: - 私有工具

    private func resetCupsState() {
        cups = [nil, nil]
        stage = .first
        lastDecisionSummary = "尚无"
        result = nil
        completedRecord = nil
        lastSource = mode
        showResult = false
    }

    private func analysisNothing() {
        analyzer.resetRuntime()
        resetLiveFeedback()
    }

    private func stopSensors() {
        activeSource = nil
        watchdogTask?.cancel()
        watchdogTask = nil
        headphone.stop()
        phone.stop()
    }

    private func syncLiveFromAnalyzer() {
        liveFlipDegrees = analyzer.liveFlipDegrees
        liveEnergy = analyzer.liveEnergy
        settleProgress = analyzer.settleProgress
        accumulatedFlipDegrees = analyzer.accumulatedFlipDegrees
        analyzerPhaseText = analyzer.phase.title
    }

    private func resetLiveFeedback() {
        liveFlipDegrees = 0
        liveEnergy = 0
        settleProgress = 0
        accumulatedFlipDegrees = 0
        analyzerPhaseText = TossPhase.idle.title
        sampleCount = 0
        latestSample = nil
    }
}
