import Foundation
import Combine

/// 历史记录本地存储：JSON 文件保存在 App 沙盒的 Documents 目录，不联网、不上传。
@MainActor
final class LocalHistoryStore: ObservableObject {
    @Published private(set) var records: [HistoryRecord] = []

    private let fileURL: URL
    private let maximumCount = 200

    init(fileManager: FileManager = .default) {
        let directory = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        fileURL = directory.appendingPathComponent("shengbei-history.json")
        load()
    }

    /// 新增一条记录（最新的排在最前），返回写入后的记录。
    @discardableResult
    func add(
        question: String,
        firstFace: CupFace,
        secondFace: CupFace,
        source: ControlMode,
        date: Date = Date()
    ) -> HistoryRecord {
        let record = HistoryRecord(
            date: date,
            question: question,
            firstFace: firstFace,
            secondFace: secondFace,
            source: source
        )
        records.insert(record, at: 0)
        if records.count > maximumCount {
            records = Array(records.prefix(maximumCount))
        }
        save()
        return record
    }

    func delete(_ record: HistoryRecord) {
        records.removeAll { $0.id == record.id }
        save()
    }

    func clear() {
        records = []
        save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else {
            records = []
            return
        }
        guard let decoded = try? JSONDecoder().decode([HistoryRecord].self, from: data) else {
            records = []
            return
        }
        records = decoded
    }

    private func save() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(records) else { return }
        try? data.write(to: fileURL, options: [.atomic])
    }
}
