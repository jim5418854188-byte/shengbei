import Foundation
import Combine
import simd

/// 校准页 ViewModel：
/// 独立持有一组运动服务（进入校准页时主流程的传感器已停止），
/// 在用户保持静止约 1.2 秒后采集平均重力方向，生成 `TossCalibration`。
@MainActor
final class CalibrationViewModel: ObservableObject {
    let mode: ControlMode

    @Published private(set) var availability: MotionAvailability = .unknown
    @Published private(set) var isListening = false
    @Published private(set) var captured: TossCalibration?
    @Published private(set) var statusText: String = ""
    @Published private(set) var progress: Double = 0
    @Published private(set) var isStable = true
    @Published private(set) var angularSpeed: Double = 0
    @Published private(set) var acceleration: Double = 0
    @Published private(set) var gravity: SIMD3<Double> = .zero
    @Published private(set) var sampleCount: Int = 0

    @Published var wearSide: WearSide
    @Published var invertAxis: Bool = false

    private let headphone = HeadphoneMotionService()
    private let phone = PhoneMotionService()
    private var accumulator = CalibrationAccumulator()
    private var capturedBaseline: SIMD3<Double>?

    private var probeTask: Task<Void, Never>?
    private var watchdogTask: Task<Void, Never>?
    private var listenGeneration = 0

    init(mode: ControlMode, defaultWearSide: WearSide) {
        self.mode = mode
        self.wearSide = defaultWearSide
    }

    // MARK: - 启动 / 停止

    /// 进入页面或点击「重新检测」时调用。
    func start() {
        resetAll()
        switch mode {
        case .simulated:
            availability = .unsupported
            statusText = "模拟模式不需要校准"
        case .phone:
            if phone.isAvailable {
                availability = .available
                beginListening()
            } else {
                availability = .unsupported
                statusText = "此设备没有可用的运动传感器"
            }
        case .airpods:
            availability = .checking
            isListening = false
            statusText = "正在检查 AirPods 运动数据…"
            let generation = listenGeneration
            probeTask = Task { [weak self] in
                guard let self else { return }
                let result = await self.headphone.probe()
                guard !Task.isCancelled, generation == self.listenGeneration else { return }
                self.availability = result
                if result == .available {
                    self.beginListening()
                } else {
                    self.statusText = result.title
                }
            }
        }
    }

    /// 离开页面时调用：停止传感器、取消所有任务。
    func stop() {
        probeTask?.cancel()
        probeTask = nil
        watchdogTask?.cancel()
        watchdogTask = nil
        listenGeneration += 1
        stopSensors()
    }

    /// 重新采集基准（保留佩戴侧 / 反转选项）。
    func recapture() {
        probeTask?.cancel()
        probeTask = nil
        stopSensors()
        captured = nil
        capturedBaseline = nil
        progress = 0
        sampleCount = 0

        if availability == .available {
            beginListening()
        } else {
            start()
        }
    }

    func setWearSide(_ side: WearSide) {
        wearSide = side
        refreshCapturedProfile()
    }

    func setInvertAxis(_ inverted: Bool) {
        invertAxis = inverted
        refreshCapturedProfile()
    }

    // MARK: - 内部

    private func resetAll() {
        probeTask?.cancel()
        probeTask = nil
        watchdogTask?.cancel()
        watchdogTask = nil
        listenGeneration += 1
        stopSensors()
        accumulator.reset()
        captured = nil
        capturedBaseline = nil
        progress = 0
        isStable = true
        angularSpeed = 0
        acceleration = 0
        sampleCount = 0
        gravity = .zero
        availability = .unknown
        statusText = ""
    }

    private func beginListening() {
        guard mode.isMotionDriven else { return }
        accumulator.reset()
        progress = 0
        sampleCount = 0
        captured = nil
        capturedBaseline = nil
        isStable = true
        isListening = true
        listenGeneration += 1
        let generation = listenGeneration
        statusText = "请保持静止，正在采集基准…"

        if mode == .airpods {
            headphone.onSample = { [weak self] sample in
                Task { @MainActor in
                    self?.handle(sample)
                }
            }
            headphone.start()
            switch headphone.availability {
            case .permissionDenied, .restricted, .unsupported, .noData, .failed:
                availability = headphone.availability
                stopSensors()
                statusText = headphone.availability.title
                return
            default:
                break
            }
        } else {
            phone.onSample = { [weak self] sample in
                Task { @MainActor in
                    self?.handle(sample)
                }
            }
            phone.start()
        }

        // 看门狗：启动后 3 秒一帧都没收到，就如实报告没有数据。
        watchdogTask?.cancel()
        watchdogTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard !Task.isCancelled, let self else { return }
            guard generation == self.listenGeneration, self.isListening, self.captured == nil else { return }
            if self.sampleCount == 0 {
                self.stopSensors()
                self.availability = .noData
                self.statusText = "没有收到运动数据"
            }
        }
    }

    private func handle(_ sample: MotionSample) {
        guard isListening, captured == nil else { return }

        gravity = sample.gravity
        angularSpeed = sample.angularSpeed
        acceleration = sample.accelerationMagnitude
        sampleCount += 1

        if CalibrationAccumulator.isMoving(sample) {
            isStable = false
            accumulator.reset()
            progress = 0
            statusText = "检测到移动，请保持静止"
            return
        }

        isStable = true
        let ready = accumulator.ingest(sample)
        progress = accumulator.progress

        if ready {
            let average = accumulator.averageGravity
            capturedBaseline = average
            captured = TossCalibration(baselineGravity: average, wearSide: wearSide, invertedAxis: invertAxis)
            isListening = false
            watchdogTask?.cancel()
            stopSensors()
            statusText = "已采集基准"
        } else {
            statusText = "请保持静止（\(Int((progress * 100).rounded()))%）"
        }
    }

    private func refreshCapturedProfile() {
        guard let baseline = capturedBaseline else { return }
        captured = TossCalibration(baselineGravity: baseline, wearSide: wearSide, invertedAxis: invertAxis)
    }

    private func stopSensors() {
        isListening = false
        headphone.onSample = nil
        phone.onSample = nil
        headphone.stop()
        phone.stop()
    }
}
