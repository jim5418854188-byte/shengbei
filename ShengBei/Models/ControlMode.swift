import Foundation

/// 驱动虚拟筊杯的输入方式。三种方式彼此独立，界面会始终标明当前方式。
enum ControlMode: String, CaseIterable, Identifiable, Codable, Sendable {
    /// 读取 AirPods 的公开 Core Motion 动作数据。
    case airpods
    /// 降级：读取 iPhone 本机的设备运动数据。
    case phone
    /// 降级：不读取任何传感器，由用户点按并用随机数生成结果。
    case simulated

    var id: String { rawValue }

    var title: String {
        switch self {
        case .airpods: "AirPods 动作"
        case .phone: "iPhone 陀螺仪"
        case .simulated: "按钮模拟"
        }
    }

    var subtitle: String {
        switch self {
        case .airpods: "用 AirPods 的姿态翻转驱动筊杯（需支持运动数据的型号并已连接）"
        case .phone: "用 iPhone 的姿态翻转驱动筊杯（无需耳机）"
        case .simulated: "不读取传感器，点按生成随机结果，界面会标注「模拟结果」"
        }
    }

    var iconName: String {
        switch self {
        case .airpods: "airpodspro"
        case .phone: "iphone"
        case .simulated: "hand.tap"
        }
    }

    /// 是否由传感器数据驱动（模拟模式不是）。
    var isMotionDriven: Bool { self != .simulated }
}

/// 耳机佩戴侧 / 坐标方向选项。
/// 左右耳的内部坐标轴方向可能不同，校准时把它作为可配置项，而不是假定天然一致。
enum WearSide: String, CaseIterable, Identifiable, Codable, Sendable {
    case unspecified
    case left
    case right

    var id: String { rawValue }

    var title: String {
        switch self {
        case .unspecified: "未指定"
        case .left: "左耳"
        case .right: "右耳"
        }
    }
}
