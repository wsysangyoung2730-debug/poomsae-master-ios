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

    #if os(iOS)
    @MainActor
    func testLoopbackAcceptsAndAcknowledgesOnlyAfterSave() async throws {
        let host = DeviceLink(loopbackOnly: true)
        let guest = DeviceLink(loopbackOnly: true)
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString + ".json")
        let library = ScoreLibrary(fileURL: file)
        host.receive = { try library.save($0) }
        defer {
            guest.disconnect()
            host.disconnect()
            try? FileManager.default.removeItem(at: file)
        }

        @MainActor
        func waitFor(_ stage: String, until condition: () -> Bool) async throws {
            let deadline = ContinuousClock.now + .seconds(8)
            while !condition() {
                if ContinuousClock.now >= deadline {
                    XCTFail("\(stage) 시간 초과. 수신 \(host.notice ?? host.statusText), 송신 \(guest.notice ?? guest.statusText)")
                    throw CancellationError()
                }
                try await Task.sleep(for: .milliseconds(25))
            }
        }

        host.host()
        try await waitFor("루프백 리스너 준비") { host.loopbackPort != nil }
        guard case .hosting(let code) = host.phase else { return XCTFail("연결 코드 없음") }
        guest.browse(localPeer: host)
        guest.join(try XCTUnwrap(guest.nearby.first), code: code)
        try await waitFor("연결 요청") { host.phase == .invited(guest.localName) }
        XCTAssertFalse(guest.isConnected)
        host.accept()
        try await waitFor("연결 수락") { guest.phase == .connected(host.localName) }

        let record = result()
        guest.prepareToSend(record)
        guest.send(record)
        let transferID = try XCTUnwrap(guest.sending)
        try await waitFor("채점 기록 수신") { host.incoming?.id == transferID }
        XCTAssertTrue(library.records.isEmpty)
        XCTAssertEqual(guest.sending, transferID)
        host.respond(save: true)
        try await waitFor("저장 응답") { guest.sending == nil }
        XCTAssertTrue(guest.isConnected)
        XCTAssertNil(guest.selection)
        XCTAssertNil(host.incoming)
        var expected = record
        expected.folderID = nil
        XCTAssertEqual(ScoreLibrary(fileURL: file).records, [expected])
    }
    #endif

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
