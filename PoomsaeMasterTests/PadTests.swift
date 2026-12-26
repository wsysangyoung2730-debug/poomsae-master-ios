import XCTest
@testable import PoomsaeMaster

final class PadTests: XCTestCase {
    func testUndoByAmountDoesNotAffectOtherKeysOrCompetitor() throws {
        var round = PracticeRound()
        round[.red].deduct(.small)
        round[.blue].deduct(.small)
        round[.blue].deduct(.large)
        round[.blue].undo(.small)
        round[.blue].undo(.small)
        XCTAssertEqual(round[.red].accuracy, 39)
        XCTAssertEqual(round[.blue].deductions, [.large])
        XCTAssertEqual(round[.blue].accuracy, 37)
        let data = try JSONEncoder().encode(round)
        XCTAssertEqual(try JSONDecoder().decode(PracticeRound.self, from: data), round)
    }

    func testRejectImpossibleValuesOnRestore() throws {
        var round = PracticeRound()
        round[.blue].deduct(.small)
        round[.blue].setMark(15, for: .rhythm)
        let data = try JSONEncoder().encode(round)
        let json = String(decoding: data, as: UTF8.self)
        for invalid in [json.replacingOccurrences(of: "15", with: "38"),
                        json.replacingOccurrences(of: "false", with: "true")] {
            let value = try JSONDecoder().decode(PracticeRound.self, from: Data(invalid.utf8))
            XCTAssertFalse(value.isValid)
        }
    }

    func testLiveCeilingDoesNotCompleteMissingInput() {
        var card = Scorecard()
        XCTAssertEqual(card.maximumPossible, 100)
        card.deduct(.large)
        XCTAssertEqual(card.maximumPossible, 97)
        card.setMark(18, for: .power)
        XCTAssertEqual(card.maximumPossible, 95)
        card.undo(.large)
        XCTAssertEqual(card.maximumPossible, 98)
        card.setMark(17, for: .energy)
        card.setMark(19, for: .rhythm)
        XCTAssertEqual(card.maximumPossible, 94)
        XCTAssertNil(card.total)
        card.confirmNoDeduction(true)
        XCTAssertEqual(card.total, card.maximumPossible)
        card.setMark(nil, for: .energy)
        XCTAssertNil(card.total)
        XCTAssertEqual(card.maximumPossible, 97)
    }

    func testTimerPauseResumeAndRestart() {
        let now = Date()
        var clock = RoundClock()
        clock.toggle(at: now)
        clock.toggle(at: now.addingTimeInterval(20.4))
        XCTAssertEqual(clock.seconds(at: now.addingTimeInterval(30)), 70)
        clock.toggle(at: now.addingTimeInterval(40))
        XCTAssertEqual(clock.seconds(at: now.addingTimeInterval(111)), 0)
        clock.toggle(at: now.addingTimeInterval(112))
        XCTAssertEqual(clock.seconds(at: now.addingTimeInterval(112)), 90)
    }

    func testPlayerNameBesideSideLabel() {
        let record = ScoreRecord(title: "연습", blueName: "청 선수", redName: "홍길동",
                                 poomsae: "고려", round: PracticeRound())
        XCTAssertEqual(record.playerNameBesideLabel(for: .blue), "선수")
        XCTAssertEqual(record.playerNameBesideLabel(for: .red), "홍길동")
        XCTAssertEqual(record.name(for: .blue), "청 선수")
    }

    func testMatchDefaultsDoNotRequirePlayerNames() {
        var setup = MatchSetup()
        setup.blueName = "  "
        setup.redName = " 홍 1 "
        XCTAssertEqual(setup.name(for: .blue), "청 선수")
        XCTAssertEqual(setup.name(for: .red), "홍 1")
        XCTAssertFalse(setup.displayTitle.isEmpty)
    }
}
