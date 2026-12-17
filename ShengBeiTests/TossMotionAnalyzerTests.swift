import XCTest
import simd
@testable import ShengBei

/// 动作分析器测试：用合成的传感器采样驱动纯逻辑分析器，不需要真机或 Core Motion。
final class TossMotionAnalyzerTests: XCTestCase {

    // 校准基准：平面朝上、重力指向设备 -Z（与 iPhone 平放屏幕朝上一致）。
    private let baseline = SIMD3<Double>(0, 0, -1)
    private let sampleInterval = 1.0 / 50.0

    // MARK: - 构造采样

    private func makeCalibration(wearSide: WearSide = .unspecified, inverted: Bool = false) -> TossCalibration {
        TossCalibration(
            baselineGravity: baseline,
            wearSide: wearSide,
            invertedAxis: inverted,
            createdAt: Date(timeIntervalSince1970: 0)
        )
    }

    /// 绕 +X 轴把设备翻转 `progress * 180°`：progress 0 → 基准，1 → 翻转半圈。
    private func rotatingSample(timestamp: TimeInterval, progress: Double, angularSpeed: Double) -> MotionSample {
        let theta = Double.pi * progress
        return MotionSample(
            timestamp: timestamp,
            gravity: SIMD3<Double>(0, sin(theta), -cos(theta)),
            userAcceleration: .zero,
            rotationRate: SIMD3<Double>(angularSpeed, 0, 0),
            quaternion: SIMD4<Double>(sin(theta / 2), 0, 0, cos(theta / 2))
        )
    }

    private func stillSample(timestamp: TimeInterval, gravity: SIMD3<Double>) -> MotionSample {
        MotionSample(
            timestamp: timestamp,
            gravity: gravity,
            userAcceleration: .zero,
            rotationRate: .zero,
            quaternion: SIMD4<Double>(0, 0, 0, 1)
        )
    }

    // MARK: - 校准与翻转角纯函数

    func testFlipAxisIsUnitAndPerpendicularToGravity() {
        let gravity = SIMD3<Double>(0.3, -0.5, -0.8)
        let axis = TossCalibration.makeFlipAxis(from: gravity)
        XCTAssertEqual(simd_length(axis), 1, accuracy: 0.0001)
        let g = gravity / simd_length(gravity)
        XCTAssertEqual(simd_dot(axis, g), 0, accuracy: 0.0001)
    }

    func testSignedFlipDegreesFollowsBaselineAndWearSide() {
        let right = makeCalibration(wearSide: .right)
        let left = makeCalibration(wearSide: .left)
        let inverted = makeCalibration(wearSide: .right, inverted: true)

        // 翻转 90° 的中间姿态，用来看方向符号。
        let halfway = SIMD3<Double>(0, 1, 0)

        let rightAngle = TossMotionAnalyzer.signedFlipDegrees(calibration: right, gravity: halfway)
        let leftAngle = TossMotionAnalyzer.signedFlipDegrees(calibration: left, gravity: halfway)
        let invertedAngle = TossMotionAnalyzer.signedFlipDegrees(calibration: inverted, gravity: halfway)

        XCTAssertEqual(abs(rightAngle), 90, accuracy: 0.5)
        XCTAssertEqual(leftAngle, -rightAngle, accuracy: 0.5)
        XCTAssertEqual(invertedAngle, -rightAngle, accuracy: 0.5)
    }

    func testSignedFlipDegreesHalfTurnIs180() {
        let calibration = makeCalibration()
        let flipped = SIMD3<Double>(0, 0, 1)
        XCTAssertEqual(abs(TossMotionAnalyzer.signedFlipDegrees(calibration: calibration, gravity: flipped)), 180, accuracy: 0.5)
        XCTAssertEqual(TossMotionAnalyzer.signedFlipDegrees(calibration: calibration, gravity: baseline), 0, accuracy: 0.5)
    }

    // MARK: - 完整翻转 → 凸面落定

    func testFullFlipWithStillnessResolvesToConvex() {
        var analyzer = TossMotionAnalyzer()
        analyzer.arm(with: makeCalibration())

        var timestamp = 0.0
        _ = analyzer.process(stillSample(timestamp: timestamp, gravity: baseline), source: .airpods)

        // 0.6 秒翻转半圈（约 180°）。
        let rotationDuration = 0.6
        let angularSpeed = Double.pi / rotationDuration
        let steps = Int(rotationDuration / sampleInterval)
        var startedCount = 0
        for step in 1...steps {
            timestamp = Double(step) * sampleInterval
            let sample = rotatingSample(
                timestamp: timestamp,
                progress: Double(step) / Double(steps),
                angularSpeed: angularSpeed
            )
            if analyzer.process(sample, source: .airpods) == .started {
                startedCount += 1
            }
        }
        XCTAssertEqual(startedCount, 1, "一次动作只应触发一次开始事件")

        // 翻转后保持不动 0.9 秒。
        var decision: TossDecision?
        let flippedGravity = SIMD3<Double>(0, 0, 1)
        for _ in 0..<45 {
            timestamp += sampleInterval
            let outcome = analyzer.process(stillSample(timestamp: timestamp, gravity: flippedGravity), source: .airpods)
            if case .resolved(let value) = outcome {
                decision = value
            }
        }

        let resolved = try? XCTUnwrap(decision)
        XCTAssertEqual(resolved?.face, .convex)
        XCTAssertEqual(resolved?.source, .airpods)
        XCTAssertLessThan(resolved?.finalGravityDot ?? 1, -0.9)
        XCTAssertGreaterThan(resolved?.accumulatedRotationDegrees ?? 0, 100)
        XCTAssertEqual(analyzer.phase, .resolved)
    }

    // MARK: - 幅度不足 → 丢弃，不猜结果

    func testSmallRotationIsDiscardedInsteadOfGuessing() {
        var analyzer = TossMotionAnalyzer()
        analyzer.arm(with: makeCalibration())

        var timestamp = 0.0
        _ = analyzer.process(stillSample(timestamp: timestamp, gravity: baseline), source: .airpods)

        // 持续 0.26 秒的轻微转动，累计翻转角远小于 55°。
        let steps = 13
        for step in 1...steps {
            timestamp = Double(step) * sampleInterval
            let sample = rotatingSample(
                timestamp: timestamp,
                progress: Double(step) * 0.05,
                angularSpeed: Double.pi
            )
            _ = analyzer.process(sample, source: .airpods)
        }
        XCTAssertEqual(analyzer.phase, .detecting)

        var discardedMessage: String?
        var resolvedDecision: TossDecision?
        for _ in 0..<45 {
            timestamp += sampleInterval
            let outcome = analyzer.process(stillSample(timestamp: timestamp, gravity: baseline), source: .airpods)
            if case .discarded(let message) = outcome { discardedMessage = message }
            if case .resolved(let value) = outcome { resolvedDecision = value }
        }

        XCTAssertNil(resolvedDecision, "翻转幅度不足时不得给出结果")
        XCTAssertNotNil(discardedMessage)
        XCTAssertTrue(discardedMessage?.contains("幅度不足") == true)
        XCTAssertEqual(analyzer.phase, .idle)
    }

    // MARK: - 校准累加器

    func testCalibrationAccumulatorRequiresStillness() {
        var accumulator = CalibrationAccumulator()
        var timestamp = 0.0
        var ready = false
        for _ in 0..<80 {
            timestamp += sampleInterval
            ready = accumulator.ingest(stillSample(timestamp: timestamp, gravity: baseline))
        }
        XCTAssertTrue(ready)
        XCTAssertGreaterThanOrEqual(accumulator.sampleCount, CalibrationAccumulator.minSamples)

        let average = accumulator.averageGravity
        XCTAssertEqual(average.x, 0, accuracy: 0.0001)
        XCTAssertEqual(average.y, 0, accuracy: 0.0001)
        XCTAssertEqual(average.z, -1, accuracy: 0.0001)

        // 一帧移动就会清零重新计时。
        let moved = MotionSample(
            timestamp: timestamp + sampleInterval,
            gravity: baseline,
            userAcceleration: .zero,
            rotationRate: SIMD3<Double>(1.2, 0, 0),
            quaternion: SIMD4<Double>(0, 0, 0, 1)
        )
        XCTAssertFalse(accumulator.ingest(moved))
        XCTAssertEqual(accumulator.sampleCount, 0)
        XCTAssertEqual(accumulator.progress, 0, accuracy: 0.0001)
    }

    // MARK: - 无校准时不出结果

    func testAnalyzerWithoutCalibrationNeverResolves() {
        var analyzer = TossMotionAnalyzer()
        let outcome = analyzer.process(rotatingSample(timestamp: 0.1, progress: 0.5, angularSpeed: 5), source: .airpods)
        XCTAssertEqual(outcome, .noChange)
        XCTAssertEqual(analyzer.phase, .idle)
    }
}
