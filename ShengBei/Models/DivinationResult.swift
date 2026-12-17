import Foundation

/// 掷筊结果：圣杯 / 笑杯 / 阴杯。
enum DivinationResult: String, Codable, CaseIterable, Identifiable, Sendable {
    case sheng
    case xiao
    case yin

    var id: String { rawValue }

    /// 现代口语名称（大字展示）。
    var title: String {
        switch self {
        case .sheng: "圣杯"
        case .xiao: "笑杯"
        case .yin: "阴杯"
        }
    }

    /// 传统写法。
    var traditionalName: String {
        switch self {
        case .sheng: "圣筊"
        case .xiao: "笑筊"
        case .yin: "阴筊"
        }
    }

    /// 两杯朝向组合。
    var patternText: String {
        switch self {
        case .sheng: "一平一凸"
        case .xiao: "两平"
        case .yin: "两凸"
        }
    }

    /// 简短判词。
    var verdict: String {
        switch self {
        case .sheng: "同意，可以继续考虑。"
        case .xiao: "暂时没有明确答复，可以再想清楚问题。"
        case .yin: "暂不建议，可以先观察或重新考虑。"
        }
    }

    /// 结果解释（弹窗正文）。
    var explanation: String {
        switch self {
        case .sheng: "一平一凸为圣筊：所问之事得到同意，可以继续考虑。"
        case .xiao: "两平为笑筊：暂时没有明确答复，可以再想清楚问题。"
        case .yin: "两凸为阴筊：暂不建议，可以先观察或重新考虑。"
        }
    }
}

/// 判定规则的唯一来源：纯函数，不依赖 UI、传感器或随机数。
/// 测试与界面都只能调用这里，不得各自复制一份规则。
enum DivinationRules {
    /// 两只虚拟杯的朝向组合决定最终结果：
    /// - 一平一凸 → 圣杯
    /// - 两平 → 笑杯
    /// - 两凸 → 阴杯
    static func judge(cupA: CupFace, cupB: CupFace) -> DivinationResult {
        switch (cupA, cupB) {
        case (.flat, .convex), (.convex, .flat):
            return .sheng
        case (.flat, .flat):
            return .xiao
        case (.convex, .convex):
            return .yin
        }
    }

    /// 便捷重载：按两次掷杯的先后顺序判定（顺序不影响结果）。
    static func judge(firstThrow: CupFace, secondThrow: CupFace) -> DivinationResult {
        judge(cupA: firstThrow, cupB: secondThrow)
    }
}
