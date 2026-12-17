import Foundation
import Combine

/// 用户设置。全部保存在本机 UserDefaults，不联网。
@MainActor
final class SettingsViewModel: ObservableObject {
    @Published var hapticsEnabled: Bool {
        didSet { defaults.set(hapticsEnabled, forKey: Keys.haptics) }
    }

    @Published var soundEnabled: Bool {
        didSet { defaults.set(soundEnabled, forKey: Keys.sound) }
    }

    @Published var reduceMotion: Bool {
        didSet { defaults.set(reduceMotion, forKey: Keys.reduceMotion) }
    }

    /// AirPods 连上时是否自动把弹窗卡片升起来（App 运行时有效）。
    @Published var autoPresentOnConnect: Bool {
        didSet { defaults.set(autoPresentOnConnect, forKey: Keys.autoPresentOnConnect) }
    }

    @Published private(set) var preferredModeRaw: String
    @Published private(set) var wearSideRaw: String
    /// 杯子材质外观（默认灰白）。
    @Published private(set) var cupFinishRaw: String

    private let defaults: UserDefaults

    private enum Keys {
        static let haptics = "shengbei.settings.haptics"
        static let sound = "shengbei.settings.sound"
        static let reduceMotion = "shengbei.settings.reduceMotion"
        static let mode = "shengbei.settings.mode"
        static let wearSide = "shengbei.settings.wearSide"
        static let cupFinish = "shengbei.settings.cupFinish"
        static let autoPresentOnConnect = "shengbei.settings.autoPresentOnConnect"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.preferredModeRaw = defaults.string(forKey: Keys.mode) ?? ControlMode.airpods.rawValue
        self.wearSideRaw = defaults.string(forKey: Keys.wearSide) ?? WearSide.unspecified.rawValue
        self.cupFinishRaw = defaults.string(forKey: Keys.cupFinish) ?? CupFinish.wood.rawValue
        self.hapticsEnabled = defaults.object(forKey: Keys.haptics) as? Bool ?? true
        self.soundEnabled = defaults.object(forKey: Keys.sound) as? Bool ?? true
        self.reduceMotion = defaults.object(forKey: Keys.reduceMotion) as? Bool ?? false
        self.autoPresentOnConnect = defaults.object(forKey: Keys.autoPresentOnConnect) as? Bool ?? true
    }

    /// 杯子材质外观。
    var cupFinish: CupFinish {
        get { CupFinish(rawValue: cupFinishRaw) ?? .wood }
        set {
            guard cupFinishRaw != newValue.rawValue else { return }
            cupFinishRaw = newValue.rawValue
            defaults.set(newValue.rawValue, forKey: Keys.cupFinish)
        }
    }

    var preferredMode: ControlMode {
        get { ControlMode(rawValue: preferredModeRaw) ?? .airpods }
        set {
            guard preferredModeRaw != newValue.rawValue else { return }
            preferredModeRaw = newValue.rawValue
            defaults.set(newValue.rawValue, forKey: Keys.mode)
        }
    }

    /// 校准时默认选用的耳机佩戴侧（仅作为新校准的初始值）。
    var wearSide: WearSide {
        get { WearSide(rawValue: wearSideRaw) ?? .unspecified }
        set {
            guard wearSideRaw != newValue.rawValue else { return }
            wearSideRaw = newValue.rawValue
            defaults.set(newValue.rawValue, forKey: Keys.wearSide)
        }
    }
}
