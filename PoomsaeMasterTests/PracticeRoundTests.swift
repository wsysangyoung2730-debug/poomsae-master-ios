import XCTest
@testable import PoomsaeMaster

final class PracticeRoundTests: XCTestCase {
    func testMaximumWithoutDeductionsRequiresExplicitReview() {
        var card = Scorecard()
        XCTAssertNil(card.presentation)
        for criterion in Criterion.allCases { card.setMark(20, for: criterion) }
        XCTAssertNil(card.total)
        card.confirmNoDeduction(true)
        XCTAssertEqual(card.total, 100)
        card.confirmNoDeduction(false)
        XCTAssertNil(card.total)
    }

    func testMissingAndClearedMarksDoNotCountAsPerfect() {
        var card = Scorecard()
        card.deduct(.small)
        card.setMark(18, for: .power)
        card.setMark(16, for: .rhythm)
        XCTAssertEqual(card.missing, [.energy])
        XCTAssertNil(card.total)
        card.setMark(19, for: .energy)
        XCTAssertEqual(card.total, 92)
        card.setMark(nil, for: .rhythm)
        XCTAssertNil(card.total)
    }

    func testOnlyValidMarksCanReplaceAnEntry() {
        var card = Scorecard()
        for value in [10, 20] {
            card.setMark(value, for: .power)
            for invalid in [9, 21] {
                card.setMark(invalid, for: .power)
                XCTAssertEqual(card.marks[.power], value)
            }
        }
    }

    func testLastUndoRequiresReviewAgain() {
        var card = Scorecard()
        card.confirmNoDeduction(true)
        card.deduct(.large)
        card.deduct(.small)
        card.confirmNoDeduction(true)
        XCTAssertFalse(card.confirmedNoDeduction)
        XCTAssertEqual(card.accuracy, 36)
        card.undoLastDeduction()
        XCTAssertEqual(card.accuracy, 37)
        card.undoLastDeduction()
        card.undoLastDeduction()
        XCTAssertEqual(card.accuracy, 40)
        XCTAssertFalse(card.accuracyReviewed)
    }

    func testAccuracyStopsAtZeroAndUndoRestoresThePreviousValue() {
        var card = Scorecard()
        for _ in 0..<13 { card.deduct(.large) }
        XCTAssertEqual(card.accuracy, 1)
        card.deduct(.large)
        card.deduct(.small)
        XCTAssertEqual(card.accuracy, 0)
        card.undoLastDeduction()
        XCTAssertEqual(card.accuracy, 1)
    }

    func testEachSideIsIndependentAndBothMustBeComplete() {
        var round = PracticeRound()
        XCTAssertFalse(round.hasInput)
        round[.blue].confirmNoDeduction(true)
        for criterion in Criterion.allCases { round[.blue].setMark(18, for: criterion) }
        XCTAssertTrue(round.hasInput)
        XCTAssertEqual(round[.red], Scorecard())
        XCTAssertFalse(round.isComplete)
        round[.red].deduct(.small)
        for criterion in Criterion.allCases { round[.red].setMark(18, for: criterion) }
        XCTAssertTrue(round.isComplete)
        XCTAssertEqual(round[.blue].total, 94)
        XCTAssertEqual(round[.red].total, 93)
        round[.red].undoLastDeduction()
        XCTAssertFalse(round.isComplete)
        round = PracticeRound()
        XCTAssertFalse(round.hasInput)
    }
}
