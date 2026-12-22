import Combine
import Foundation

@MainActor
final class ScoreLibrary: ObservableObject {
    private struct Archive: Codable {
        var version = 1
        var folders: [ScoreFolder] = []
        var records: [ScoreRecord] = []

        var isValid: Bool {
            let ids = Set(folders.map(\.id))
            return version == 1 && folders.allSatisfy(\.isValid)
                && ids.count == folders.count
                && Set(folders.map(\.comparisonKey)).count == folders.count
                && Set(records.map(\.id)).count == records.count
                && records.allSatisfy { $0.isValid && ($0.folderID.map(ids.contains) ?? true) }
        }

        func checkFolder(_ folder: ScoreFolder) throws {
            guard folder.isValid else { throw LibraryError.invalidName }
            if folders.contains(where: { $0.id != folder.id && $0.comparisonKey == folder.comparisonKey }) {
                throw LibraryError.duplicateName
            }
        }

        mutating func move(_ recordID: UUID, to folderID: UUID?) throws {
            try checkDestination(folderID)
            guard let index = records.firstIndex(where: { $0.id == recordID }) else {
                throw LibraryError.recordMissing
            }
            records[index].folderID = folderID
        }

        func checkDestination(_ id: UUID?) throws {
            if let id, !folders.contains(where: { $0.id == id }) {
                throw LibraryError.folderMissing
            }
        }
    }

    @Published private var archive = Archive()
    @Published private(set) var loadError: String?
    private let fileURL: URL

    var records: [ScoreRecord] { archive.records }
    var folders: [ScoreFolder] { archive.folders }

    init(fileURL: URL = URL.applicationSupportDirectory.appending(path: "ScoreLibrary.json")) {
        self.fileURL = fileURL
        reload()
    }

    func reload() {
        do {
            let data = try Data(contentsOf: fileURL)
            var restored = try JSONDecoder().decode(Archive.self, from: data)
            guard restored.isValid else { throw LibraryError.unreadable }
            restored.records.sort { $0.date > $1.date }
            archive = restored
            loadError = nil
        } catch CocoaError.fileReadNoSuchFile {
            archive = Archive()
            loadError = nil
        } catch {
            // 읽기 실패 시 기존 파일을 빈 보관함으로 덮어쓰지 않는다.
            loadError = LibraryError.unreadable.localizedDescription
        }
    }

    func save(_ record: ScoreRecord) throws {
        guard loadError == nil else { throw LibraryError.unreadable }
        guard record.isValid else { throw LibraryError.invalidScore }
        if let saved = records.first(where: { $0.id == record.id }) {
            // 수신 기기에서 폴더를 옮긴 뒤 같은 결과가 재전송되어도 분류를 유지한다.
            var incoming = record
            incoming.folderID = saved.folderID
            guard saved == incoming else { throw LibraryError.conflict }
            return
        }
        try update { archive in
            try archive.checkDestination(record.folderID)
            let index = archive.records.firstIndex { $0.date <= record.date } ?? archive.records.endIndex
            archive.records.insert(record, at: index)
        }
    }

    @discardableResult
    func createFolder(_ name: String) throws -> UUID {
        try createFolder(name, moving: nil)
    }

    func createFolder(_ name: String, moving recordID: UUID?) throws -> UUID {
        let folder = ScoreFolder(id: UUID(), name: name.trimmingCharacters(in: .whitespacesAndNewlines))
        try update { archive in
            try archive.checkFolder(folder)
            archive.folders.insert(folder, at: 0)
            if let recordID {
                try archive.move(recordID, to: folder.id)
            }
        }
        return folder.id
    }

    func renameFolder(_ id: UUID, to name: String) throws {
        let folder = ScoreFolder(id: id, name: name.trimmingCharacters(in: .whitespacesAndNewlines))
        try update { archive in
            try archive.checkFolder(folder)
            guard let index = archive.folders.firstIndex(where: { $0.id == id }) else {
                throw LibraryError.folderMissing
            }
            archive.folders[index] = folder
        }
    }

    func deleteFolder(_ id: UUID) throws {
        try update { archive in
            try archive.checkDestination(id)
            archive.folders.removeAll { $0.id == id }
            for index in archive.records.indices where archive.records[index].folderID == id {
                archive.records[index].folderID = nil
            }
        }
    }

    func move(_ recordID: UUID, to folderID: UUID?) throws {
        try update { try $0.move(recordID, to: folderID) }
    }

    func deleteRecord(_ id: UUID) throws {
        try update { archive in
            guard let index = archive.records.firstIndex(where: { $0.id == id }) else {
                throw LibraryError.recordMissing
            }
            archive.records.remove(at: index)
        }
    }

    private func update(_ apply: (inout Archive) throws -> Void) throws {
        guard loadError == nil else { throw LibraryError.unreadable }
        var next = archive
        try apply(&next)
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(next)
            #if os(iOS)
            try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
            #else
            try data.write(to: fileURL, options: .atomic)
            #endif
            archive = next
        } catch {
            throw LibraryError.writeFailed
        }
    }
}

private enum LibraryError: LocalizedError {
    case invalidName, duplicateName, folderMissing, recordMissing, invalidScore, conflict, unreadable, writeFailed

    var errorDescription: String? {
        switch self {
        case .invalidName: "폴더명은 1~32자로 입력해 주세요. ‘전체’와 ‘미분류’는 사용할 수 없어요."
        case .duplicateName: "같은 이름의 폴더가 있어요."
        case .folderMissing: "폴더를 찾을 수 없어요. 다른 폴더를 선택해 주세요."
        case .recordMissing: "이미 삭제한 기록이에요."
        case .invalidScore: "경기 정보와 두 선수의 채점 항목을 확인해 주세요."
        case .conflict: "같은 기록 번호로 다른 채점 결과가 저장되어 있어요."
        case .unreadable: "기존 기록을 읽지 못했어요. 보관함을 다시 불러와 주세요."
        case .writeFailed: "변경 사항을 저장하지 못했어요. 기기의 저장 공간을 확인해 주세요."
        }
    }
}
