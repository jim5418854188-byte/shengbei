import XCTest
@testable import ShengBei

/// 规则纯函数测试：界面与这里调用的是同一个 `DivinationRules`。
final class DivinationRulesTests: XCTestCase {

    func testFlatAndConvexIsShengRegardlessOfOrder() {
        XCTAssertEqual(DivinationRules.judge(cupA: .flat, cupB: .convex), .sheng)
        XCTAssertEqual(DivinationRules.judge(cupA: .convex, cupB: .flat), .sheng)
        XCTAssertEqual(DivinationRules.judge(firstThrow: .flat, secondThrow: .convex), .sheng)
        XCTAssertEqual(DivinationRules.judge(firstThrow: .convex, secondThrow: .flat), .sheng)
    }

    func testTwoFlatIsXiao() {
        XCTAssertEqual(DivinationRules.judge(cupA: .flat, cupB: .flat), .xiao)
        XCTAssertEqual(DivinationRules.judge(firstThrow: .flat, secondThrow: .flat), .xiao)
    }

    func testTwoConvexIsYin() {
        XCTAssertEqual(DivinationRules.judge(cupA: .convex, cupB: .convex), .yin)
        XCTAssertEqual(DivinationRules.judge(firstThrow: .convex, secondThrow: .convex), .yin)
    }

    func testAllFourCombinationsAreCovered() {
        let combinations: [(CupFace, CupFace)] = [
            (.flat, .flat), (.flat, .convex), (.convex, .flat), (.convex, .convex)
        ]
        for (a, b) in combinations {
            let result = DivinationRules.judge(cupA: a, cupB: b)
            XCTAssertFalse(result.title.isEmpty)
            XCTAssertFalse(result.explanation.isEmpty)
            XCTAssertFalse(result.patternText.isEmpty)
        }
        XCTAssertEqual(DivinationResult.allCases.count, 3)
    }

    func testHistoryRecordUsesSharedRuleAndTrimsQuestion() {
        let record = HistoryRecord(
            question: "  明天适合出门吗？  ",
            firstFace: .flat,
            secondFace: .convex,
            source: .airpods
        )
        XCTAssertEqual(record.result, .sheng)
        XCTAssertEqual(record.question, "明天适合出门吗？")
        XCTAssertEqual(record.sourceDisplay, "AirPods 动作驱动")
    }

    func testEmptyQuestionDisplay() {
        let record = HistoryRecord(question: "   ", firstFace: .convex, secondFace: .convex, source: .simulated)
        XCTAssertEqual(record.questionDisplay, "未填写问题")
        XCTAssertEqual(record.result, .yin)
        XCTAssertEqual(record.sourceDisplay, "模拟结果")
    }

    func testSimulatedDecisionIsAlwaysMarkedAsSimulated() {
        for face in CupFace.allCases {
            let decision = TossDecision.simulated(face: face)
            XCTAssertEqual(decision.source, .simulated)
            XCTAssertEqual(decision.face, face)
            XCTAssertEqual(decision.confidence, 1, accuracy: 0.0001)
            XCTAssertTrue(decision.reason.contains("随机数"))
        }
    }
}
