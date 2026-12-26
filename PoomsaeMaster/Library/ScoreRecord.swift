import Foundation

struct ScoreRecord: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let date: Date
    var title: String
    var blueName: String
    var redName: String
    var poomsae: String
    var round: PracticeRound
    var folderID: UUID?

    init(id: UUID = UUID(), date: Date = Date(), title: String, blueName: String,
         redName: String, poomsae: String, round: PracticeRound, folderID: UUID? = nil) {
        self.id = id
        self.date = date
        self.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        self.blueName = blueName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.redName = redName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.poomsae = poomsae.trimmingCharacters(in: .whitespacesAndNewlines)
        self.round = round
        self.folderID = folderID
    }

    func name(for side: Side) -> String {
        side == .blue ? blueName : redName
    }

    func playerNameBesideLabel(for side: Side) -> String {
        let player = name(for: side)
        return player == side.name ? "선수" : player
    }

    // 네트워크와 디스크에서 복원한 값도 직접 입력한 기록과 같은 기준으로 검사한다.
    var isValid: Bool {
        round.isValid && round.isComplete
            && (Date.distantPast...Date.distantFuture).contains(date)
            && title.isScoreLabel(limit: 80)
            && [blueName, redName, poomsae].allSatisfy { $0.isScoreLabel(limit: 40) }
    }
}

struct ScoreFolder: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    var name: String

    var isValid: Bool {
        name.isScoreLabel(limit: 32) && name != "전체" && name != "미분류"
    }

    var comparisonKey: String {
        name.folding(options: [.caseInsensitive, .widthInsensitive], locale: Locale(identifier: "ko_KR"))
    }
}

private extension String {
    func isScoreLabel(limit: Int) -> Bool {
        !isEmpty && count <= limit && self == trimmingCharacters(in: .whitespacesAndNewlines)
            && rangeOfCharacter(from: CharacterSet.newlines.union(.controlCharacters)) == nil
    }
}
