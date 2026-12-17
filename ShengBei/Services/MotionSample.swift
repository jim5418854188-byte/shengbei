import Foundation
import simd

/// 传感器一次采样的统一表示。AirPods 与 iPhone 两条路径都转换成它，
/// 这样分析器与界面不需要知道数据来自哪种设备。
struct MotionSample: Equatable, Sendable {
    /// 传感器时间戳（秒，since boot）；同一路径内单调递增，用于计算 dt。
    let timestamp: TimeInterval
    /// 重力向量（设备坐标系，g）。
    let gravity: SIMD3<Double>
    /// 用户施加的加速度（设备坐标系，g，已去除重力）。
    let userAcceleration: SIMD3<Double>
    /// 旋转角速度（设备坐标系，rad/s）。
    let rotationRate: SIMD3<Double>
    /// 姿态四元数（x, y, z, w）。
    let quaternion: SIMD4<Double>

    var angularSpeed: Double { simd_length(rotationRate) }
    var accelerationMagnitude: Double { simd_length(userAcceleration) }

    var normalizedGravity: SIMD3<Double> {
        let g = gravity
        let length = simd_length(g)
        return length > 0.0001 ? g / length : SIMD3<Double>(0, 0, -1)
    }
}

/// 由 `MotionSample` 计算出的单次掷杯判定结果，保留可解释的中间量，供调试视图展示。
struct TossDecision: Equatable, Sendable {
    let face: CupFace
    let source: ControlMode
    /// 0…1，越大表示末态越明确。
    let confidence: Double
    /// 落定瞬间重力方向相对校准基准翻转的角度。
    let flipDegrees: Double
    /// 末态重力方向与校准基准重力方向的点积（1 = 未翻，-1 = 翻转半圈）。
    let finalGravityDot: Double
    let peakAngularSpeed: Double
    let accumulatedRotationDegrees: Double
    /// 给人看的判定依据说明。
    let reason: String

    var confidenceText: String {
        "\(Int((confidence * 100).rounded()))%"
    }
}

extension TossDecision {
    /// 仅用于「按钮模拟」：随机数只允许出现在这里，并且 source 固定为 `.simulated`。
    static func simulated(face: CupFace) -> TossDecision {
        TossDecision(
            face: face,
            source: .simulated,
            confidence: 1,
            flipDegrees: face == .convex ? 180 : 0,
            finalGravityDot: 0,
            peakAngularSpeed: 0,
            accumulatedRotationDegrees: 0,
            reason: "按钮模拟：由随机数生成，未使用任何传感器数据"
        )
    }
}
