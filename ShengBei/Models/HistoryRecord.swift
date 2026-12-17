import Foundation

/// 一次已完成掷筊的历史记录。只保存在本机文件里。
struct HistoryRecord: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let date: Date
    /// 已去除首尾空白；空字符串代表用户没有填写问题。
    let question: String
    let firstFace: CupFace
    let secondFace: CupFace
    let result: DivinationResult
    let source: ControlMode

    init(
        id: UUID = UUID(),
        date: Date = Date(),
        question: String,
        firstFace: CupFace,
        secondFace: CupFace,
        source: ControlMode
    ) {
        self.id = id
        self.date = date
        self.question = question.trimmingCharacters(in: .whitespacesAndNewlines)
        self.firstFace = firstFace
        self.secondFace = secondFace
        self.result = DivinationRules.judge(cupA: firstFace, cupB: secondFace)
        self.source = source
    }

    var questionDisplay: String {
        question.isEmpty ? "未填写问题" : question
    }

    var facesDescription: String {
        "\(firstFace.shortTitle) · \(secondFace.shortTitle)"
    }

    var sourceDisplay: String {
        source == .simulated ? "模拟结果" : "\(source.title)驱动"
    }
}
