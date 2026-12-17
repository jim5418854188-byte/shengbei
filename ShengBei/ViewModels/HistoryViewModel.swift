import Foundation
import Combine

/// 历史记录页：把本地存储的记录暴露给界面，并提供删除 / 清空。
@MainActor
final class HistoryViewModel: ObservableObject {
    @Published private(set) var records: [HistoryRecord] = []

    private let store: LocalHistoryStore

    init(store: LocalHistoryStore) {
        self.store = store
        self.records = store.records
    }

    func refresh() {
        records = store.records
    }

    func delete(_ record: HistoryRecord) {
        store.delete(record)
        records = store.records
    }

    func clearAll() {
        store.clear()
        records = store.records
    }
}
