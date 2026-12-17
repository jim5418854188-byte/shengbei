import Foundation
import Combine

/// 首页：只负责问题输入的状态与长度限制。
@MainActor
final class HomeViewModel: ObservableObject {
    static let maxLength = 120

    @Published var question: String = ""

    /// 发送给后续流程的问题文本（已去除首尾空白；空字符串表示未填写）。
    var trimmedQuestion: String {
        question.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func limitQuestion(_ value: String) {
        guard value.count > Self.maxLength else { return }
        question = String(value.prefix(Self.maxLength))
    }
}
