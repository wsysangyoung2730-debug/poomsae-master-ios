import Foundation

struct MatchSetup: Identifiable, Sendable {
    let id = UUID()
    var title = ""
    var blueName = ""
    var redName = ""
    var poomsae = "태극 8장"
    var folderID: UUID?

    var displayTitle: String {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return clean.isEmpty ? "\(poomsae) 연습" : clean
    }

    func name(for side: Side) -> String {
        let label = (side == .blue ? blueName : redName).trimmingCharacters(in: .whitespacesAndNewlines)
        return label.isEmpty ? side.name : label
    }
}

/// 타이머는 참고용이다. 일시 정지한 시간은 제외하고 종료 시에도 점수는 건드리지 않는다.
struct RoundClock {
    private var start: Date?
    private var remaining: TimeInterval = 90
    var isRunning: Bool { start != nil }

    func seconds(at date: Date) -> Int {
        Int(timeLeft(at: date).rounded(.up))
    }

    private func timeLeft(at date: Date) -> TimeInterval {
        guard let start else { return remaining }
        return max(0, remaining - max(0, date.timeIntervalSince(start)))
    }

    mutating func toggle(at date: Date) {
        if seconds(at: date) == 0 { self = RoundClock() }
        remaining = timeLeft(at: date)
        start = isRunning ? nil : date
    }
}
