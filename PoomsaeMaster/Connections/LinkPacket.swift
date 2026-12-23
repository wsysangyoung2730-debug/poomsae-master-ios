import Foundation

/// 기록 ID는 중복 저장 방지에, 전송 ID는 재시도 전후의 응답 구분에 쓴다.
struct ScoreTransfer: Codable, Equatable {
    let id: UUID
    let record: ScoreRecord

    init(record: ScoreRecord) {
        var copy = record
        copy.folderID = nil
        self.record = copy
        self.id = UUID()
    }

    enum Status: String, Codable {
        case saved, declined, failed
    }

    func store(using save: ((ScoreRecord) throws -> Void)?) -> Status {
        guard record.isValid, record.folderID == nil, let save else { return .failed }
        do {
            try save(record)
            return .saved
        } catch {
            return .failed
        }
    }
}

enum LinkPacket: Codable, Equatable {
    case hello(String)
    case accepted
    case record(ScoreTransfer)
    case receipt(UUID, ScoreTransfer.Status)

    // TCP 스트림에서 메시지 하나씩 읽도록 본문 앞에 바이트 수를 기록한다.
    private static let maxLength = 32_768

    static func length(from header: Data) -> Int? {
        guard header.count == 4 else { return nil }
        let length = header.reduce(0) { ($0 << 8) | Int($1) }
        return (1...maxLength).contains(length) ? length : nil
    }

    func framed() -> Data? {
        guard let body = try? JSONEncoder().encode(self), body.count <= Self.maxLength else { return nil }
        return withUnsafeBytes(of: UInt32(body.count).bigEndian) { Data($0) } + body
    }

    static func decode(_ data: Data) -> Self? {
        guard data.count <= maxLength, let packet = try? JSONDecoder().decode(Self.self, from: data) else {
            return nil
        }
        switch packet {
        case .hello(let name):
            guard isDeviceName(name) else { return nil }
        case .record(let transfer):
            guard transfer.record.isValid, transfer.record.folderID == nil else { return nil }
        default: break
        }
        return packet
    }

    static func isDeviceName(_ name: String) -> Bool {
        name.hasPrefix("PM-") && name.utf8.count == 7 && name.utf8.dropFirst(3).allSatisfy { (48...57).contains($0) }
    }
}
