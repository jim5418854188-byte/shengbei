import Foundation
import Combine

/// 设备检查页：按选择的输入方式做真实检查。
/// - AirPods：权限 + `isDeviceMotionAvailable` + 6 秒内是否收到真实数据；
/// - iPhone：是否真的能收到设备运动数据；
/// - 模拟：无需检查。
@MainActor
final class DeviceCheckViewModel: ObservableObject {
    @Published private(set) var state: MotionAvailability = .unknown
    @Published private(set) var isChecking = false
    @Published private(set) var phoneAvailable = false

    private let headphone = HeadphoneMotionService()
    private let phone = PhoneMotionService()
    private var checkTask: Task<Void, Never>?
    private var generation = 0

    func run(mode: ControlMode) {
        generation += 1
        let current = generation
        checkTask?.cancel()
        checkTask = nil
        headphone.stop()
        phone.stop()
        phoneAvailable = false

        switch mode {
        case .simulated:
            state = .unknown
            isChecking = false

        case .phone:
            state = .checking
            isChecking = true
            checkTask = Task { [weak self] in
                guard let self else { return }
                let ok = await self.phone.probe()
                guard !Task.isCancelled, current == self.generation else { return }
                self.phoneAvailable = ok
                self.state = ok ? .available : .noData
                self.isChecking = false
            }

        case .airpods:
            state = .checking
            isChecking = true
            checkTask = Task { [weak self] in
                guard let self else { return }
                let result = await self.headphone.probe()
                guard !Task.isCancelled, current == self.generation else { return }
                self.state = result
                self.isChecking = false
            }
        }
    }

    func cancel() {
        generation += 1
        checkTask?.cancel()
        checkTask = nil
        headphone.stop()
        phone.stop()
    }
}
