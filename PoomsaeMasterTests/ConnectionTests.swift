import XCTest
@testable import PoomsaeMaster

final class ConnectionTests: XCTestCase {
    private func result() -> ScoreRecord {
        var round = PracticeRound()
        for side in Side.allCases {
            round[side].confirmNoDeduction(true)
            for criterion in Criterion.allCases {
                round[side].setMark(18, for: criterion)
            }
        }
        return ScoreRecord(title: "연습 경기", blueName: "청", redName: "홍",
                           poomsae: "태극 1장", round: round, folderID: UUID())
    }

    func testShareRemovesLocalFolderAndPreservesScores() throws {
        let record = result()
        let first = ScoreTransfer(record: record)
        let packet = LinkPacket.record(first)
        let bytes = try XCTUnwrap(packet.framed())
        XCTAssertEqual(LinkPacket.length(from: bytes.prefix(4)), bytes.count - 4)
        XCTAssertEqual(LinkPacket.decode(bytes.dropFirst(4)), packet)
        XCTAssertNil(first.record.folderID)
        XCTAssertEqual(first.record.round, record.round)
        XCTAssertEqual(first.record.id, record.id)
        XCTAssertNotEqual(first.id, ScoreTransfer(record: record).id)
    }

    func testRejectsMalformedOrIncompletePackets() throws {
        XCTAssertNil(LinkPacket.length(from: Data([0, 0])))
        XCTAssertNil(LinkPacket.length(from: Data([0, 0, 0, 0])))
        XCTAssertNil(LinkPacket.length(from: Data([255, 255, 255, 255])))
        XCTAssertNil(LinkPacket.decode(Data("garbage".utf8)))
        XCTAssertNil(LinkPacket.decode(try JSONEncoder().encode(LinkPacket.hello("PM-1234\n"))))
        var incomplete = result()
        incomplete.round = PracticeRound()
        let transfer = ScoreTransfer(record: incomplete)
        XCTAssertNil(LinkPacket.decode(try JSONEncoder().encode(LinkPacket.record(transfer))))
        XCTAssertEqual(transfer.store { _ in XCTFail("미완료 기록 저장 시도") }, .failed)
    }

    func testRejectsRemoteFolderAssignment() throws {
        struct RemoteTransfer: Encodable {
            let id = UUID()
            let record: ScoreRecord
        }
        let payload = try JSONEncoder().encode(RemoteTransfer(record: result()))
        let foreign = try JSONDecoder().decode(ScoreTransfer.self, from: payload)
        let bytes = try JSONEncoder().encode(LinkPacket.record(foreign))
        XCTAssertNil(LinkPacket.decode(bytes))
        XCTAssertEqual(foreign.store { _ in XCTFail("상대 기기의 폴더를 지정할 수 없음") }, .failed)
    }

    func testReceiptsKeepSeparateTransferIDs() throws {
        for status in [ScoreTransfer.Status.saved, .declined, .failed] {
            let id = UUID()
            let receipt = LinkPacket.receipt(id, status)
            XCTAssertEqual(LinkPacket.decode(try JSONEncoder().encode(receipt)), receipt)
        }
    }

    func testReceiptRequiresSuccessfulPersistence() {
        let transfer = ScoreTransfer(record: result())
        XCTAssertEqual(transfer.store(using: nil), .failed)
        XCTAssertEqual(transfer.store { _ in throw CocoaError(.fileWriteUnknown) }, .failed)
        var saved: ScoreRecord?
        XCTAssertEqual(transfer.store { saved = $0 }, .saved)
        XCTAssertEqual(saved, transfer.record)
    }
}
