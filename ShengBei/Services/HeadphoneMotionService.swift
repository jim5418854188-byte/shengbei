import Foundation
import Combine
import CoreMotion

/// 运动数据可用性的运行时检测结果（如实描述，不把「蓝牙已连接」等同于「传感器可用」）。
enum MotionAvailability: Equatable, Sendable {
    case unknown
    /// 正在检查权限并等待第一帧真实数据。
    case checking
    /// 确实收到了设备运动数据。
    case available
    case permissionDenied
    case restricted
    /// 系统报告当前耳机不支持运动数据。
    case unsupported
    /// 权限未被拒绝，但等待期间没有收到任何数据。
    case noData
    case failed(String)

    var isUsable: Bool { self == .available }

    var title: String {
        switch self {
        case .unknown: "尚未检查"
        case .checking: "正在检查…"
        case .available: "运动数据可用"
        case .permissionDenied: "运动权限被拒绝"
        case .restricted: "运动权限受限"
        case .unsupported: "当前设备不支持运动数据"
        case .noData: "没有收到运动数据"
        case .failed(let message): "检查失败：\(message)"
        }
    }

    var detail: String {
        switch self {
        case .unknown:
            "点「重新检查」开始检测。"
        case .checking:
            "正在请求运动权限并等待 AirPods 的第一帧真实运动数据，请保持耳机连接。"
        case .available:
            "已经真实收到设备运动数据；这只是动作驱动的虚拟掷杯，不代表真实物理落地朝向。"
        case .permissionDenied:
            "请到 设置 → 隐私与安全性 → 运动与健身 中允许本应用使用运动数据，然后重新检查。也可以改用 iPhone 陀螺仪或按钮模拟。"
        case .restricted:
            "系统限制了运动数据访问（例如开启了屏幕使用时间限制）。可以改用 iPhone 陀螺仪或按钮模拟。"
        case .unsupported:
            "系统报告当前耳机不支持运动数据。AirPods 3 / 4 / Pro / Max 等支持头部追踪的型号才可用，并且需要已连接。也可以改用 iPhone 陀螺仪或按钮模拟。"
        case .noData:
            "没有收到 AirPods 运动数据。请确认 AirPods 已连接并在使用中（尝试戴回耳中），并在首次弹窗中允许「运动与健身」权限。若仍无数据，请改用 iPhone 陀螺仪或按钮模拟。"
        case .failed(let message):
            "\(message) 可以重试，或改用 iPhone 陀螺仪 / 按钮模拟。"
        }
    }
}

/// AirPods 运动数据服务（只使用公开的 `CMHeadphoneMotionManager`）。
///
/// 说明：
/// - 同一时刻 Core Motion 只提供**一只**耳机的运动数据，本服务不区分左右耳；
/// - 不读取麦克风，不做声学回声识别；
/// - `probe()` 会真实地等待第一帧数据来判断「是否可用」，而不是仅凭型号名称或蓝牙连接。
final class HeadphoneMotionService: NSObject, ObservableObject {
    @Published private(set) var availability: MotionAvailability = .unknown
    @Published private(set) var isStreaming = false
    @Published private(set) var isConnected = false
    @Published private(set) var sampleCount = 0
    @Published private(set) var lastSample: MotionSample?
    @Published private(set) var lastErrorText: String?

    /// 每收到一帧数据回调一次（主线程）。
    var onSample: ((MotionSample) -> Void)?
    /// 支持运动数据的 AirPods 连上时回调（主线程）。
    /// 弹窗式界面用它实现「耳机一连上，卡片自己从底部升起来」；
    /// iOS 没有「打开耳机盒就唤醒 App」的公开 API，所以这个回调只在 App 运行时有效。
    var onConnect: (() -> Void)?
    /// 数据流中断 / 耳机断开时回调（主线程），附带可直接展示的原因。
    var onDisconnect: ((String) -> Void)?

    private let manager = CMHeadphoneMotionManager()
    private let queue: OperationQueue = {
        let queue = OperationQueue()
        queue.name = "ShengBei.HeadphoneMotion"
        queue.maxConcurrentOperationCount = 1
        queue.qualityOfService = .userInteractive
        return queue
    }()

    private var probeInProgress = false
    /// 区分先后两次检查：旧的检查被取消后若晚一步返回，不得停掉新检查的数据流。
    private var activeProbeToken: UUID?

    override init() {
        super.init()
        manager.delegate = self
    }

    /// 当前系统授权状态（只读查询，不触发弹窗）。
    var authorizationStatus: CMAuthorizationStatus {
        CMHeadphoneMotionManager.authorizationStatus()
    }

    /// 运行时检查：
    /// 1. 权限是否被拒绝 / 受限；
    /// 2. `isDeviceMotionAvailable` 是否为 true；
    /// 3. 启动更新后，最多等待 6 秒，看是否真的收到第一帧数据。
    ///
    /// 首次调用可能触发系统的「运动与健身」权限弹窗。检查结束后会自动停止数据流。
    @MainActor
    func probe() async -> MotionAvailability {
        stop()

        let status = CMHeadphoneMotionManager.authorizationStatus()
        if status == .denied {
            availability = .permissionDenied
            return availability
        }
        if status == .restricted {
            availability = .restricted
            return availability
        }

        guard manager.isDeviceMotionAvailable else {
            availability = .unsupported
            return availability
        }

        availability = .checking
        let token = UUID()
        activeProbeToken = token
        probeInProgress = true
        sampleCount = 0
        isConnected = false
        lastErrorText = nil
        startUpdates()

        let deadline = Date().addingTimeInterval(6.0)
        var received = false
        while Date() < deadline {
            if Task.isCancelled { break }
            try? await Task.sleep(nanoseconds: 120_000_000)
            if Task.isCancelled { break }
            if sampleCount > 0 {
                received = true
                break
            }
        }

        // 如果这次检查已被更新的检查 / 手动 stop 接管，只返回结果，不改动当前数据流。
        guard activeProbeToken == token else {
            return received ? .available : availability
        }
        activeProbeToken = nil
        probeInProgress = false
        stop()

        let finalStatus = CMHeadphoneMotionManager.authorizationStatus()
        if received, finalStatus != .denied, finalStatus != .restricted {
            availability = .available
        } else if finalStatus == .denied {
            availability = .permissionDenied
        } else if finalStatus == .restricted {
            availability = .restricted
        } else if let error = lastErrorText {
            availability = .failed(error)
        } else {
            availability = .noData
        }
        return availability
    }

    /// 开始持续读取。调用前应先通过 `probe()` 确认可用。
    func start() {
        switch CMHeadphoneMotionManager.authorizationStatus() {
        case .denied:
            availability = .permissionDenied
            return
        case .restricted:
            availability = .restricted
            return
        default:
            break
        }

        guard manager.isDeviceMotionAvailable else {
            availability = .unsupported
            return
        }

        if !manager.isDeviceMotionActive {
            startUpdates()
        }
        isStreaming = true
    }

    /// 停止读取（离开掷筊页、进入后台、结束掷杯、校准结束等都需要调用）。
    func stop() {
        if manager.isDeviceMotionActive {
            manager.stopDeviceMotionUpdates()
        }
        isStreaming = false
        isConnected = false
    }

    // MARK: - 内部

    private func startUpdates() {
        guard !manager.isDeviceMotionActive else { return }
        manager.startDeviceMotionUpdates(to: queue) { [weak self] motion, error in
            if let error {
                let message = error.localizedDescription
                DispatchQueue.main.async {
                    self?.handleStreamError(message)
                }
                return
            }
            guard let motion else { return }
            let sample = MotionSample(deviceMotion: motion)
            DispatchQueue.main.async {
                self?.handle(sample)
            }
        }
    }

    private func handle(_ sample: MotionSample) {
        let firstFrame = !isConnected
        sampleCount += 1
        lastSample = sample
        isConnected = true
        if firstFrame { onConnect?() }
        if !probeInProgress, availability != .available {
            availability = .available
        }
        if isStreaming {
            onSample?(sample)
        }
    }

    private func handleStreamError(_ message: String) {
        lastErrorText = message
        guard !probeInProgress else { return }
        guard isStreaming else { return }
        isStreaming = false
        isConnected = false
        onDisconnect?("耳机运动数据中断：\(message)")
    }

    private func handleDisconnect(reason: String) {
        guard !probeInProgress else { return }
        let wasActive = isStreaming || isConnected
        isStreaming = false
        isConnected = false
        if wasActive {
            onDisconnect?(reason)
        }
    }
}

extension HeadphoneMotionService: CMHeadphoneMotionManagerDelegate {
    func headphoneMotionManagerDidConnect(_ manager: CMHeadphoneMotionManager) {
        DispatchQueue.main.async { [weak self] in
            guard let self, !self.probeInProgress else { return }
            let wasConnected = self.isConnected
            self.isConnected = true
            if self.availability != .available {
                self.availability = .available
            }
            if !wasConnected { self.onConnect?() }
        }
    }

    func headphoneMotionManagerDidDisconnect(_ manager: CMHeadphoneMotionManager) {
        DispatchQueue.main.async { [weak self] in
            self?.handleDisconnect(reason: "AirPods 已断开连接")
        }
    }
}

extension MotionSample {
    /// 把 Core Motion 的 `CMDeviceMotion` 转换为统一的采样结构。
    init(deviceMotion motion: CMDeviceMotion) {
        let q = motion.attitude.quaternion
        self.init(
            timestamp: motion.timestamp,
            gravity: SIMD3<Double>(motion.gravity.x, motion.gravity.y, motion.gravity.z),
            userAcceleration: SIMD3<Double>(
                motion.userAcceleration.x,
                motion.userAcceleration.y,
                motion.userAcceleration.z
            ),
            rotationRate: SIMD3<Double>(
                motion.rotationRate.x,
                motion.rotationRate.y,
                motion.rotationRate.z
            ),
            quaternion: SIMD4<Double>(q.x, q.y, q.z, q.w)
        )
    }
}
