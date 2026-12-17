import Foundation

/// 筊杯朝向：平面 / 凸面。
enum CupFace: String, Codable, CaseIterable, Identifiable, Sendable {
    case flat
    case convex

    var id: String { rawValue }

    /// 界面展示用的完整名称。
    var title: String {
        switch self {
        case .flat: "平面"
        case .convex: "凸面"
        }
    }

    /// 结果文案里用的单字简称。
    var shortTitle: String {
        switch self {
        case .flat: "平"
        case .convex: "凸"
        }
    }
}

/// 一次完整掷筊由两次虚拟掷杯组成：第一掷对应第 1 只虚拟杯，第二掷对应第 2 只。
enum ThrowStage: Int, CaseIterable, Sendable {
    case first = 0
    case second = 1

    var title: String {
        switch self {
        case .first: "第一掷"
        case .second: "第二掷"
        }
    }

    /// 当前掷对应哪一只虚拟杯。
    var cupIndex: Int { rawValue }
}
