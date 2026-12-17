import Foundation
import simd

// MARK: - 校准数据

/// 一次动作基准校准的结果。
///
/// 语义说明：这里保存的是「重力方向基准 + 翻转轴方向」，只用于驱动屏幕上的虚拟筊杯，
/// 不代表 AirPods 在真实物理世界中的落地朝向。
struct TossCalibration: Codable, Equatable, Sendable {
    /// 校准时静止状态下的重力向量（设备坐标系，已归一化）。
    var baselineGravityX: Double
    var baselineGravityY: Double
    var baselineGravityZ: Double
    /// 左右耳坐标差异 / 手动反转的可配置项。
    var wearSide: WearSide
    var invertedAxis: Bool
    var createdAt: Date

    init(baselineGravity: SIMD3<Double>, wearSide: WearSide, invertedAxis: Bool, createdAt: Date = Date()) {
        let length = simd_length(baselineGravity)
        let normalized = length > 0.0001 ? baselineGravity / length : SIMD3<Double>(0, 0, -1)
        self.baselineGravityX = normalized.x
        self.baselineGravityY = normalized.y
        self.baselineGravityZ = normalized.z
        self.wearSide = wearSide
        self.invertedAxis = invertedAxis
        self.createdAt = createdAt
    }

    var baselineGravity: SIMD3<Double> {
        SIMD3<Double>(baselineGravityX, baselineGravityY, baselineGravityZ)
    }

    var normalizedBaselineGravity: SIMD3<Double> {
        let g = baselineGravity
        let length = simd_length(g)
        return length > 0.0001 ? g / length : SIMD3<Double>(0, 0, -1)
    }

    /// 屏幕翻转轴：基准重力与设备 X 轴张成的、垂直于重力的方向。
    var flipAxis: SIMD3<Double> {
        Self.makeFlipAxis(from: normalizedBaselineGravity)
    }

    /// 实际积分与显示使用的轴（已包含佩戴侧 / 反转配置）。
    var effectiveAxis: SIMD3<Double> {
        flipAxis * axisSign
    }

    /// 左耳与右耳的坐标轴方向可能相反；`invertedAxis` 允许用户手动纠正。
    var axisSign: Double {
        let sideSign: Double = wearSide == .left ? -1 : 1
        return sideSign * (invertedAxis ? -1 : 1)
    }

    /// 用重力和设备 X 轴构造一条与重力垂直的翻转轴；退化时退回到 Z 轴。
    static func makeFlipAxis(from gravity: SIMD3<Double>) -> SIMD3<Double> {
        let length = simd_length(gravity)
        let g = length > 0.0001 ? gravity / length : SIMD3<Double>(0, 0, -1)
        let xAxis = SIMD3<Double>(1, 0, 0)
        var axis = xAxis - g * simd_dot(xAxis, g)
        if simd_length(axis) < 0.2 {
            let zAxis = SIMD3<Double>(0, 0, 1)
            axis = zAxis - g * simd_dot(zAxis, g)
        }
        let axisLength = simd_length(axis)
        return axisLength > 0.0001 ? axis / axisLength : SIMD3<Double>(1, 0, 0)
    }
}

// MARK: - 阈值

/// 动作识别阈值。全部集中在这里，方便根据真机手感调整。
struct TossThresholds: Equatable, Sendable {
    /// 进入「正在翻转」所需的最小角速度（rad/s），需要持续 `activationHold` 秒。
    var activationAngularSpeed: Double = 0.9
    /// 进入「正在翻转」所需的最小用户加速度（g），需要持续 `activationHold` 秒。
    var activationAcceleration: Double = 0.12
    /// 激活判定需要持续的时长（秒）。
    var activationHold: Double = 0.16

    /// 判定「已停稳」时允许的最大角速度（rad/s），比激活阈值更严格，形成滞回。
    var settleAngularSpeed: Double = 0.24
    /// 判定「已停稳」时允许的最大用户加速度（g）。
    var settleAcceleration: Double = 0.06
    /// 需要连续静止多久才落定（秒）。
    var settleHold: Double = 0.70

    /// 一次有效动作的最短持续时间（秒）。
    var minimumActiveDuration: Double = 0.22
    /// 超过该时长仍未停稳，则放弃本次动作（秒）。
    var maximumActiveDuration: Double = 8.0
    /// 有效动作至少需要累计翻转的角度（度）。
    var minimumRotationDegrees: Double = 55
    /// 末态重力点积绝对值超过该阈值时，以重力方向为准判定平 / 凸。
    var flipDotThreshold: Double = 0.20
    /// 显示角度的低通滤波时间常数（秒），让屏幕翻转更顺滑。
    var displayTimeConstant: Double = 0.09
    /// 动作能量条的低通滤波时间常数（秒）。
    var energyTimeConstant: Double = 0.10
}

// MARK: - 分析器状态

enum TossPhase: Equatable, Sendable {
    case idle
    case detecting
    case settling
    case resolved

    var title: String {
        switch self {
        case .idle: "待机"
        case .detecting: "动作中"
        case .settling: "等停稳"
        case .resolved: "已落定"
        }
    }
}

enum TossOutcome: Equatable, Sendable {
    case noChange
    case started
    case resolved(TossDecision)
    case discarded(String)
}

// MARK: - 纯函数：由基准与当前重力求有符号翻转角

extension TossMotionAnalyzer {
    /// 计算从校准基准重力转到 `gravity` 的有符号角度（度），绕校准翻转轴。
    /// 0° = 与基准同向（平面朝上），±180° = 翻转半圈（凸面朝上）。
    static func signedFlipDegrees(calibration: TossCalibration, gravity: SIMD3<Double>) -> Double {
        let current = gravity
        let currentLength = simd_length(current)
        guard currentLength > 0.0001 else { return 0 }
        let g = current / currentLength
        let b = calibration.normalizedBaselineGravity
        let axis = calibration.effectiveAxis
        let x = simd_dot(b, g)
        let y = simd_dot(simd_cross(b, g), axis)
        return atan2(y, x) * 180.0 / .pi
    }
}

// MARK: - 动作分析器

/// 由连续的 `MotionSample` 判断一次虚拟掷杯：
///
/// 1. 用户翻转设备时，角速度 / 加速度超过阈值并持续一小段时间 → `started`；
/// 2. 设备静止后连续稳定 `settleHold` 秒 → 依据末态重力方向（辅以累计翻转角）判定平面 / 凸面 → `resolved`；
/// 3. 翻转幅度不足或动作超时 → `discarded`。
///
/// 该结构不依赖 Core Motion、不持有任何全局状态，也不含随机数，便于单元测试。
struct TossMotionAnalyzer {
    let thresholds: TossThresholds
    private(set) var calibration: TossCalibration?

    private(set) var phase: TossPhase = .idle
    /// 供界面实时使用的翻转角度（度）。0 = 基准（平面朝上），±180 = 翻转半圈（凸面朝上）。
    private(set) var liveFlipDegrees: Double = 0
    /// 0…1 的动作强度，供界面显示实时运动反馈。
    private(set) var liveEnergy: Double = 0
    /// 0…1 的停稳确认进度。
    private(set) var settleProgress: Double = 0
    private(set) var accumulatedFlipDegrees: Double = 0
    private(set) var peakAngularSpeed: Double = 0

    private var activeStart: TimeInterval?
    private var activeAccum: Double = 0
    private var settleAccum: Double = 0
    private var accumulatedFlip: Double = 0
    private var lastTimestamp: TimeInterval?
    private var filteredEnergy: Double = 0
    private var displayedFlipDegrees: Double = 0
    private var rawFlipUnwrapped: Double = 0
    private var lastRawFlipDegrees: Double = 0
    private var hasReceivedSample = false

    init(thresholds: TossThresholds = TossThresholds()) {
        self.thresholds = thresholds
    }

    /// 设置校准并清空运行时状态。
    mutating func arm(with calibration: TossCalibration) {
        self.calibration = calibration
        resetRuntime()
    }

    /// 清除校准与运行时状态。
    mutating func disarm() {
        calibration = nil
        resetRuntime()
    }

    /// 进入下一掷前清空运行时状态，但保留校准。
    mutating func rearmForNextThrow() {
        resetRuntime()
    }

    mutating func resetRuntime() {
        phase = .idle
        liveFlipDegrees = 0
        liveEnergy = 0
        settleProgress = 0
        accumulatedFlipDegrees = 0
        peakAngularSpeed = 0
        activeStart = nil
        activeAccum = 0
        settleAccum = 0
        accumulatedFlip = 0
        lastTimestamp = nil
        filteredEnergy = 0
        displayedFlipDegrees = 0
        rawFlipUnwrapped = 0
        lastRawFlipDegrees = 0
        hasReceivedSample = false
    }

    /// 输入一帧采样，返回本次采样触发的状态变化。
    mutating func process(_ sample: MotionSample, source: ControlMode) -> TossOutcome {
        guard let calibration else { return .noChange }

        var dt = 0.0
        if let last = lastTimestamp, sample.timestamp > last {
            let delta = sample.timestamp - last
            // 时间戳间隔过大（例如数据中断后恢复）不参与积分。
            if delta < 0.6 { dt = min(delta, 0.12) }
        }
        lastTimestamp = sample.timestamp
        let isFirst = !hasReceivedSample

        let omega = sample.angularSpeed
        let accel = sample.accelerationMagnitude

        // --- 实时展示：连续展开的翻转角（避免 ±180° 处跳变） ---
        let rawFlip = Self.signedFlipDegrees(calibration: calibration, gravity: sample.gravity)
        if isFirst {
            lastRawFlipDegrees = rawFlip
            rawFlipUnwrapped = rawFlip
        } else {
            var deltaAngle = rawFlip - lastRawFlipDegrees
            while deltaAngle > 180 { deltaAngle -= 360 }
            while deltaAngle < -180 { deltaAngle += 360 }
            rawFlipUnwrapped += deltaAngle
            lastRawFlipDegrees = rawFlip
        }
        if isFirst {
            displayedFlipDegrees = rawFlipUnwrapped
        } else if dt > 0 {
            let alpha = 1 - exp(-dt / max(thresholds.displayTimeConstant, 0.02))
            displayedFlipDegrees += (rawFlipUnwrapped - displayedFlipDegrees) * alpha
        }
        liveFlipDegrees = displayedFlipDegrees

        // --- 实时展示：动作能量 ---
        let angularPart = omega / max(thresholds.activationAngularSpeed * 3.0, 0.01)
        let accelerationPart = accel / max(thresholds.activationAcceleration * 4.0, 0.001)
        let rawEnergy = max(0, min(1, max(angularPart, accelerationPart)))
        if isFirst {
            filteredEnergy = rawEnergy
        } else if dt > 0 {
            let beta = 1 - exp(-dt / max(thresholds.energyTimeConstant, 0.02))
            filteredEnergy += (rawEnergy - filteredEnergy) * beta
        }
        liveEnergy = filteredEnergy
        hasReceivedSample = true

        let activeNow = omega > thresholds.activationAngularSpeed || accel > thresholds.activationAcceleration
        return processState(sample: sample, dt: dt, omega: omega, activeNow: activeNow, source: source, calibration: calibration)
    }

    private mutating func processState(
        sample: MotionSample,
        dt: Double,
        omega: Double,
        activeNow: Bool,
        source: ControlMode,
        calibration: TossCalibration
    ) -> TossOutcome {
        let now = sample.timestamp
        let stillNow = omega < thresholds.settleAngularSpeed
            && sample.accelerationMagnitude < thresholds.settleAcceleration

        switch phase {
        case .idle, .resolved:
            if activeNow {
                if activeStart == nil {
                    activeStart = now
                    activeAccum = 0
                    accumulatedFlip = 0
                    accumulatedFlipDegrees = 0
                    peakAngularSpeed = 0
                }
                activeAccum += dt
                peakAngularSpeed = max(peakAngularSpeed, omega)
                if activeAccum >= thresholds.activationHold {
                    phase = .detecting
                    settleAccum = 0
                    settleProgress = 0
                    return .started
                }
            } else {
                activeStart = nil
                activeAccum = 0
            }

        case .detecting, .settling:
            guard let start = activeStart else {
                phase = .idle
                return .noChange
            }

            peakAngularSpeed = max(peakAngularSpeed, omega)
            accumulatedFlip += simd_dot(sample.rotationRate, calibration.effectiveAxis) * dt
            accumulatedFlipDegrees = accumulatedFlip * 180.0 / .pi

            if stillNow {
                settleAccum += dt
                settleProgress = min(1, settleAccum / max(thresholds.settleHold, 0.01))
                if settleAccum > 0.001 { phase = .settling }
            } else {
                settleAccum = 0
                settleProgress = 0
                phase = .detecting
            }

            let activeDuration = now - start
            if activeDuration > thresholds.maximumActiveDuration {
                resetRuntime()
                return .discarded("动作时间过长，本次未计数。翻转半圈后请停稳。")
            }

            if settleAccum >= thresholds.settleHold, activeDuration >= thresholds.minimumActiveDuration {
                if let decision = makeDecision(sample: sample, calibration: calibration, source: source) {
                    phase = .resolved
                    settleProgress = 1
                    liveEnergy = 0
                    liveFlipDegrees = displayedFlipDegrees
                    return .resolved(decision)
                }
                let peak = peakAngularSpeed
                resetRuntime()
                if peak < thresholds.activationAngularSpeed {
                    return .discarded("动作太轻，未形成有效翻转。请把设备翻转半圈以上再停稳。")
                }
                return .discarded("翻转幅度不足，请把设备翻转半圈以上再停稳。")
            }
        }

        return .noChange
    }

    private func makeDecision(
        sample: MotionSample,
        calibration: TossCalibration,
        source: ControlMode
    ) -> TossDecision? {
        let rotationDegrees = accumulatedFlip * 180.0 / .pi
        let dot = simd_dot(calibration.normalizedBaselineGravity, sample.normalizedGravity)

        // 动作必须足够明显：角速度曾经超过阈值，且累计翻转达到最小角度。
        guard peakAngularSpeed >= thresholds.activationAngularSpeed,
              abs(rotationDegrees) >= thresholds.minimumRotationDegrees else {
            return nil
        }

        let face: CupFace
        let basis: String
        if abs(dot) >= thresholds.flipDotThreshold {
            // 末态朝向接近平放 / 倒扣：直接用重力方向判定最可靠。
            face = dot < 0 ? .convex : .flat
            basis = "末态重力方向"
        } else {
            // 接近侧立（90° 附近）：用累计翻转角回退判定，保证结果仍是确定的。
            let folded = abs(rotationDegrees).truncatingRemainder(dividingBy: 360)
            face = (folded > 90 && folded < 270) ? .convex : .flat
            basis = "累计翻转角回退"
        }

        let rotationFactor = min(1, abs(rotationDegrees) / 180.0)
        let confidence = min(1, max(0.35, abs(dot) * 0.65 + rotationFactor * 0.35))
        let reason = String(
            format: "峰值 %.2f rad/s，累计翻转 %.0f°，末态重力点积 %.2f（%@）",
            peakAngularSpeed,
            abs(rotationDegrees),
            dot,
            basis
        )

        return TossDecision(
            face: face,
            source: source,
            confidence: confidence,
            flipDegrees: liveFlipDegrees,
            finalGravityDot: dot,
            peakAngularSpeed: peakAngularSpeed,
            accumulatedRotationDegrees: abs(rotationDegrees),
            reason: reason
        )
    }
}

// MARK: - 校准采样累加器（纯逻辑）

/// 在用户保持静止时累加重力向量，得到稳定的基准重力方向。
struct CalibrationAccumulator {
    static let requiredDuration: Double = 1.2
    static let maxAngularSpeed: Double = 0.35
    static let maxAcceleration: Double = 0.08
    static let minSamples: Int = 12

    private(set) var stableDuration: Double = 0
    private(set) var sampleCount: Int = 0
    private var gravitySum = SIMD3<Double>.zero
    private var lastTimestamp: TimeInterval?

    var progress: Double {
        min(1, stableDuration / Self.requiredDuration)
    }

    var isReady: Bool {
        stableDuration >= Self.requiredDuration && sampleCount >= Self.minSamples
    }

    static func isMoving(_ sample: MotionSample) -> Bool {
        sample.angularSpeed > maxAngularSpeed || sample.accelerationMagnitude > maxAcceleration
    }

    var averageGravity: SIMD3<Double> {
        sampleCount > 0 ? gravitySum / Double(sampleCount) : .zero
    }

    mutating func reset() {
        stableDuration = 0
        sampleCount = 0
        gravitySum = .zero
        lastTimestamp = nil
    }

    /// 输入一帧采样；若检测到移动会自动清零重新计时。返回当前是否已收集到稳定基准。
    mutating func ingest(_ sample: MotionSample) -> Bool {
        guard !Self.isMoving(sample), simd_length(sample.gravity) > 0.5 else {
            reset()
            lastTimestamp = sample.timestamp
            return false
        }

        var dt = 0.0
        if let last = lastTimestamp, sample.timestamp > last {
            let delta = sample.timestamp - last
            if delta < 0.5 { dt = delta }
        }
        lastTimestamp = sample.timestamp

        gravitySum += sample.gravity
        sampleCount += 1
        stableDuration += dt
        return isReady
    }
}
