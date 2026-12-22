import XCTest
@testable import PoomsaeMaster

@MainActor
final class LibraryTests: XCTestCase {
    private func temporaryArchive() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock { try FileManager.default.removeItem(at: directory) }
        return directory.appending(path: "scores.json")
    }

    private func record(date: Date = Date(), folderID: UUID? = nil) -> ScoreRecord {
        var round = PracticeRound()
        round[.blue].confirmNoDeduction(true)
        round[.red].deduct(.large)
        for criterion in Criterion.allCases {
            round[.blue].setMark(18, for: criterion)
            round[.red].setMark(17, for: criterion)
        }
        return ScoreRecord(date: date, title: "연습 경기", blueName: "청 선수", redName: "홍 선수",
                           poomsae: "고려", round: round, folderID: folderID)
    }

    func testPersistenceOrderAndFolderDeletion() throws {
        let url = try temporaryArchive()
        let library = ScoreLibrary(fileURL: url)
        let first = try library.createFolder("  예선 ")
        let second = try library.createFolder("본선")
        try library.renameFolder(first, to: "오전 예선")
        let recent = record(folderID: first)
        let older = record(date: recent.date.addingTimeInterval(-30))
        try library.save(recent)
        try library.save(older)

        let reloaded = ScoreLibrary(fileURL: url)
        XCTAssertNil(reloaded.loadError)
        XCTAssertEqual(reloaded.records, [recent, older])
        XCTAssertEqual(reloaded.folders.map(\.name), ["본선", "오전 예선"])
        try reloaded.move(older.id, to: second)
        try reloaded.deleteFolder(first)
        library.reload()
        XCTAssertEqual(library.folders.map(\.id), [second])
        XCTAssertEqual(library.records.map(\.folderID), [nil, second])
        XCTAssertEqual(library.records.map(\.round), [recent.round, older.round])
        try library.deleteRecord(older.id)
        XCTAssertEqual(ScoreLibrary(fileURL: url).records.map(\.id), [recent.id])
    }

    func testRetransmissionPreservesLocalFolderAndRejectsConflictingScore() throws {
        let library = ScoreLibrary(fileURL: try temporaryArchive())
        let received = record()
        try library.save(received)
        let folder = try library.createFolder("받은 기록")
        try library.move(received.id, to: folder)
        let expected = library.records
        let data = try JSONEncoder().encode(received)
        try library.save(JSONDecoder().decode(ScoreRecord.self, from: data))
        var changed = received
        changed.round[.red].deduct(.small)
        XCTAssertThrowsError(try library.save(changed))
        XCTAssertEqual(library.records, expected)
    }

    func testInvalidLabelsScoresAndFoldersLeaveArchiveUnchanged() throws {
        let library = ScoreLibrary(fileURL: try temporaryArchive())
        let folder = try library.createFolder("Final")
        for name in ["  ", "미분류", "전체", "FINal", "줄\n바꿈", String(repeating: "가", count: 33)] {
            XCTAssertThrowsError(try library.createFolder(name))
        }
        XCTAssertThrowsError(try library.renameFolder(folder, to: " "))
        XCTAssertThrowsError(try library.save(record(folderID: UUID())))
        var invalid = record()
        invalid.blueName = " "
        XCTAssertThrowsError(try library.save(invalid))
        invalid = record()
        invalid.round[.blue].setMark(nil, for: .energy)
        XCTAssertThrowsError(try library.save(invalid))
        XCTAssertTrue(library.records.isEmpty)
        XCTAssertEqual(library.folders.map(\.name), ["Final"])
    }

    func testMovingIntoNewFolderSavesBothChangesOrNeither() throws {
        let url = try temporaryArchive()
        let library = ScoreLibrary(fileURL: url)
        let item = record()
        try library.save(item)
        XCTAssertThrowsError(try library.createFolder("새 폴더", moving: UUID()))
        XCTAssertTrue(library.folders.isEmpty)
        let folderID = try library.createFolder("새 폴더", moving: item.id)
        let reloaded = ScoreLibrary(fileURL: url)
        XCTAssertEqual(reloaded.folders.map(\.id), [folderID])
        XCTAssertEqual(reloaded.records.first?.folderID, folderID)
    }

    func testUnreadableArchiveCannotBeOverwritten() throws {
        let url = try temporaryArchive()
        let damaged = Data("invalid".utf8)
        try damaged.write(to: url)
        let library = ScoreLibrary(fileURL: url)
        XCTAssertNotNil(library.loadError)
        XCTAssertThrowsError(try library.save(record()))
        XCTAssertThrowsError(try library.createFolder("보관함"))
        XCTAssertEqual(try Data(contentsOf: url), damaged)
    }

    func testWriteFailureDoesNotPublishUnsavedChanges() throws {
        let url = try temporaryArchive()
        let library = ScoreLibrary(fileURL: url)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        XCTAssertThrowsError(try library.save(record()))
        XCTAssertTrue(library.records.isEmpty)
    }
}
