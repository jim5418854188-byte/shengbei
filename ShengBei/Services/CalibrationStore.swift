import Foundation
import Combine

/// 保存每种动作输入方式的校准基准（本机 UserDefaults，JSON 编码）。
@MainActor
final class CalibrationStore: ObservableObject {
    @Published private(set) var profiles: [String: TossCalibration] = [:]

    private let defaults: UserDefaults
    private let storageKey = "shengbei.calibration.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        load()
    }

    func calibration(for mode: ControlMode) -> TossCalibration? {
        profiles[mode.rawValue]
    }

    func hasCalibration(for mode: ControlMode) -> Bool {
        profiles[mode.rawValue] != nil
    }

    func save(_ calibration: TossCalibration, for mode: ControlMode) {
        guard mode.isMotionDriven else { return }
        profiles[mode.rawValue] = calibration
        persist()
    }

    func remove(for mode: ControlMode) {
        profiles.removeValue(forKey: mode.rawValue)
        persist()
    }

    func removeAll() {
        profiles.removeAll()
        persist()
    }

    private func load() {
        guard let data = defaults.data(forKey: storageKey) else { return }
        guard let decoded = try? JSONDecoder().decode([String: TossCalibration].self, from: data) else {
            // 旧数据损坏时直接丢弃，避免阻塞启动；下次校准时重新写入。
            profiles = [:]
            return
        }
        profiles = decoded.filter { ControlMode(rawValue: $0.key)?.isMotionDriven == true }
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(profiles) else { return }
        defaults.set(data, forKey: storageKey)
    }
}
