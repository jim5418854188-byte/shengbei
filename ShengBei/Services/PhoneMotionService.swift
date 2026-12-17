import Foundation
import Combine
import CoreMotion

/// iPhone 本机运动数据服务（降级模式）。
/// 使用公开的 `CMMotionManager` 读取 deviceMotion，与 AirPods 路径共用同一套分析器。
final class PhoneMotionService: ObservableObject {
    @Published private(set) var isStreaming = false
    @Published private(set) var sampleCount = 0
    @Published private(set) var lastSample: MotionSample?
    @Published private(set) var lastErrorText: String?

    var onSample: ((MotionSample) -> Void)?

    private let manager = CMMotionManager()
    private let queue: OperationQueue = {
        let queue = OperationQueue()
        queue.name = "ShengBei.PhoneMotion"
        queue.maxConcurrentOperationCount = 1
        queue.qualityOfService = .userInteractive
        return queue
    }()

    /// 模拟器通常没有设备运动数据。
    var isAvailable: Bool { manager.isDeviceMotionAvailable }

    /// 真实启动一次并等待首帧，确认这台设备真的能提供运动数据。
    @MainActor
    func probe() async -> Bool {
        stop()
        guard manager.isDeviceMotionAvailable else { return false }
        sampleCount = 0
        start()
        let deadline = Date().addingTimeInterval(1.8)
        var received = false
        while Date() < deadline {
            if Task.isCancelled { break }
            try? await Task.sleep(nanoseconds: 100_000_000)
            if Task.isCancelled { break }
            if sampleCount > 0 {
                received = true
                break
            }
        }
        stop()
        return received
    }

    func start() {
        guard manager.isDeviceMotionAvailable else { return }
        guard !manager.isDeviceMotionActive else {
            isStreaming = true
            return
        }

        manager.deviceMotionUpdateInterval = 1.0 / 40.0
        manager.startDeviceMotionUpdates(using: .xArbitraryZVertical, to: queue) { [weak self] motion, error in
            if let error {
                let message = error.localizedDescription
                DispatchQueue.main.async {
                    self?.lastErrorText = message
                    self?.isStreaming = false
                    self?.manager.stopDeviceMotionUpdates()
                }
                return
            }
            guard let motion else { return }
            let sample = MotionSample(deviceMotion: motion)
            DispatchQueue.main.async {
                guard let self else { return }
                self.sampleCount += 1
                self.lastSample = sample
                if self.isStreaming {
                    self.onSample?(sample)
                }
            }
        }
        isStreaming = true
    }

    func stop() {
        if manager.isDeviceMotionActive {
            manager.stopDeviceMotionUpdates()
        }
        isStreaming = false
    }
}
