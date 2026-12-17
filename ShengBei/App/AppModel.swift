import SwiftUI
import Combine

/// 应用级依赖容器：设置、历史、校准、触觉与音效。
/// 把子对象的 `objectWillChange` 转发给自己，这样界面只需观察一个环境对象。
@MainActor
final class AppModel: ObservableObject {
    let settings: SettingsViewModel
    let historyStore: LocalHistoryStore
    let calibrationStore: CalibrationStore
    let haptics: HapticsService
    let sound: SoundService

    private var cancellables = Set<AnyCancellable>()

    init() {
        let settings = SettingsViewModel()
        let historyStore = LocalHistoryStore()
        let calibrationStore = CalibrationStore()
        let haptics = HapticsService()
        let sound = SoundService()

        self.settings = settings
        self.historyStore = historyStore
        self.calibrationStore = calibrationStore
        self.haptics = haptics
        self.sound = sound

        settings.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
        historyStore.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
        calibrationStore.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
    }
}
