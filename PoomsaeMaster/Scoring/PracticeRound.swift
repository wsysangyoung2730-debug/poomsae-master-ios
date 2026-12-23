enum Side: String, CaseIterable, Codable, Sendable {
    case blue, red

    var other: Self { self == .blue ? .red : .blue }
    var name: String { self == .blue ? "청 선수" : "홍 선수" }
}

enum Criterion: String, CaseIterable, Codable, Sendable {
    case power = "속도와 힘"
    case rhythm = "조화"
    case energy = "기의 표현"
}

enum Deduction: Int, CaseIterable, Codable, Sendable {
    case small = 1
    case large = 3
}

/// 한 심판이 한 품새를 채점한다. 점수는 모두 0.1점 단위 정수로 보관한다.
struct Scorecard: Equatable, Codable, Sendable {
    static let markRange = 10...20

    private(set) var deductions: [Deduction] = []
    private(set) var confirmedNoDeduction = false
    private(set) var marks: [Criterion: Int] = [:]

    // 저장 파일과 다른 기기에서 받은 점수도 입력 화면과 같은 제약을 따른다.
    var isValid: Bool {
        guard deductions.count <= 40, !confirmedNoDeduction || deductions.isEmpty,
              marks.values.allSatisfy(Self.markRange.contains) else { return false }
        return deductions.dropLast().reduce(0) { $0 + $1.rawValue } < 40
    }

    var accuracy: Int {
        max(0, 40 - deductions.reduce(0) { $0 + $1.rawValue })
    }

    var accuracyReviewed: Bool { confirmedNoDeduction || !deductions.isEmpty }
    var missing: [Criterion] { Criterion.allCases.filter { marks[$0] == nil } }

    var presentation: Int? {
        missing.isEmpty ? marks.values.reduce(0, +) : nil
    }

    /// 전광판의 입력 중 상한. 저장·전송은 반드시 total로 판별한다.
    var maximumPossible: Int {
        accuracy + Criterion.allCases.reduce(0) { $0 + (marks[$1] ?? Self.markRange.upperBound) }
    }

    var total: Int? {
        guard accuracyReviewed, let presentation else { return nil }
        return accuracy + presentation
    }

    mutating func confirmNoDeduction(_ confirmed: Bool) {
        confirmedNoDeduction = confirmed && deductions.isEmpty
    }

    mutating func deduct(_ deduction: Deduction) {
        guard accuracy > 0 else { return }
        confirmedNoDeduction = false
        deductions.append(deduction)
    }

    mutating func undo(_ deduction: Deduction) {
        if let index = deductions.lastIndex(of: deduction) { deductions.remove(at: index) }
    }

    mutating func undoLastDeduction() {
        _ = deductions.popLast()
    }

    mutating func setMark(_ mark: Int?, for criterion: Criterion) {
        if let mark, !Self.markRange.contains(mark) { return }
        marks[criterion] = mark
    }
}

struct PracticeRound: Equatable, Codable, Sendable {
    private var blue = Scorecard()
    private var red = Scorecard()

    subscript(side: Side) -> Scorecard {
        get { side == .blue ? blue : red }
        set {
            switch side {
            case .blue: blue = newValue
            case .red: red = newValue
            }
        }
    }

    var isValid: Bool { blue.isValid && red.isValid }
    var isComplete: Bool { blue.total != nil && red.total != nil }
    var hasInput: Bool { self != PracticeRound() }
}
