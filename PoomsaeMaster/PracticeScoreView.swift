import SwiftUI

@MainActor
private final class PracticeSession: ObservableObject {
    @Published var round = PracticeRound()
    @Published var selected = Side.blue
    @Published var clock = RoundClock()
    @Published var confirmingReset = false
    @Published var confirmingExit = false
    @Published var showingResults = false
    @Published var error: String?

    func reset() {
        round = PracticeRound()
        selected = .blue
        clock = RoundClock()
    }
}

struct PracticeScoreView: View {
    let setup: MatchSetup
    let exit: () -> Void
    let finish: (PracticeRound) throws -> Void
    var finishTitle = "기록 저장"
    @StateObject private var model = PracticeSession()

    var body: some View {
        LandscapePad {
            VStack(spacing: 6) {
                if model.showingResults {
                    review
                } else {
                    HStack(spacing: 8) {
                        board(.blue)
                        timer
                        board(.red)
                    }
                    HStack(spacing: 9) {
                        GeometryReader { proxy in
                            let width = max(104, proxy.size.width * 0.198)
                            HStack(spacing: 9) {
                                AccuracyBank(side: .blue, card: $model.round[.blue])
                                    .frame(width: width)
                                PresentationPad(round: $model.round, selected: $model.selected)
                                AccuracyBank(side: .red, card: $model.round[.red])
                                    .frame(width: width)
                            }
                        }
                    }
                    tools
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .lineLimit(1)
            .buttonStyle(.plain)
            .foregroundStyle(.white)
        }
        .alert("채점을 그만할까요?", isPresented: $model.confirmingExit) {
            Button("계속 채점", role: .cancel) {}
            Button("저장하지 않고 나가기", role: .destructive, action: exit)
        } message: {
            Text("지금 입력한 청·홍 점수는 사라집니다.")
        }
        .alert("처음부터 채점할까요?", isPresented: $model.confirmingReset) {
            Button("취소", role: .cancel) {}
            Button("초기화", role: .destructive) { model.reset() }
        } message: {
            Text("청·홍 점수와 타이머를 초기화합니다.")
        }
        .alert("기록을 저장할 수 없습니다", isPresented: Binding(
            get: { model.error != nil }, set: { if !$0 { model.error = nil } }
        )) {
            Button("확인", role: .cancel) {}
        } message: { Text(model.error ?? "") }
    }

    private func board(_ side: Side) -> some View {
        let card = model.round[side]
        return Button { model.selected = side } label: {
            HStack(spacing: 8) {
                Text(side.label)
                    .font(.system(size: 16, weight: .heavy))
                    .frame(width: 30, height: 30)
                    .background(.white.opacity(0.18), in: Circle())
                Text(setup.name(for: side) == side.name ? "선수" : setup.name(for: side))
                    .font(.system(size: 17, weight: .bold))
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                if card.total == nil {
                    Text("최대").font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white.opacity(0.85))
                }
                Text(points(card.total ?? card.maximumPossible))
                    .font(.system(size: 31, weight: .black, design: .rounded))
                    .monospacedDigit()
                    .fixedSize()
                    .contentTransition(.numericText())
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(LinearGradient(colors: [side.fill, side.fill.opacity(0.4)],
                                       startPoint: .leading, endPoint: .trailing),
                        in: RoundedRectangle(cornerRadius: 15))
            .overlay {
                RoundedRectangle(cornerRadius: 15).strokeBorder(
                    .white.opacity(model.selected == side ? 0.8 : 0), lineWidth: 1.5)
            }
        }
        .accessibilityLabel(side.playerLabel(setup.name(for: side)))
        .accessibilityValue(card.total.map { points($0) + "점" } ?? "채점 중, 최대 " + points(card.maximumPossible) + "점")
        .accessibilityAddTraits(model.selected == side ? .isSelected : [])
    }

    private var timer: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { context in
            let seconds = model.clock.seconds(at: context.date)
            let running = model.clock.isRunning && seconds > 0
            Button { model.clock.toggle(at: Date()) } label: {
                VStack(spacing: 2) {
                    Text(setup.poomsae).font(.system(size: 13, weight: .medium))
                    HStack(spacing: 5) {
                        Image(systemName: running ? "pause.fill" : "play.fill")
                            .font(.system(size: 12))
                        Text(String(format: "%d:%02d", seconds / 60, seconds % 60))
                            .font(.system(size: 23, weight: .bold, design: .rounded)).monospacedDigit()
                    }
                    .foregroundStyle(seconds == 0 ? Side.red.tint : Color.pmAccent)
                }
                .frame(width: 106, height: 52)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("\(setup.poomsae) 타이머 " + (running ? "일시 정지" : "시작"))
            .accessibilityValue("\(seconds)초")
        }
    }

    private var tools: some View {
        let card = model.round[model.selected]
        let ready = model.round.isComplete
        let next = model.selected.other
        return HStack(spacing: 8) {
            Button {
                if model.round.hasInput { model.confirmingExit = true } else { exit() }
            } label: {
                Label("나가기", systemImage: "xmark")
                    .frame(minWidth: 70, minHeight: 44)
            }
            Button { model.confirmingReset = true } label: {
                Label("초기화", systemImage: "arrow.counterclockwise")
                    .frame(minWidth: 76, minHeight: 44)
            }
            Spacer(minLength: 0)
            if !card.accuracyReviewed {
                Text("\(model.selected.label) 감점 또는 ‘감점 없음’을 선택하세요")
                    .foregroundStyle(.secondary).minimumScaleFactor(0.65)
            } else if !card.missing.isEmpty {
                Text("\(model.selected.label) 표현력 \(card.missing.count)개 남음").foregroundStyle(.secondary)
            }
            Button {
                if ready {
                    if model.clock.isRunning && model.clock.seconds(at: Date()) > 0 {
                        model.clock.toggle(at: Date())
                    }
                    model.showingResults = true
                } else {
                    model.selected = next
                }
            } label: {
                Label(ready ? "결과 확인" : "\(next.label) 채점", systemImage: "arrow.right")
                    .frame(minWidth: 120, minHeight: 44)
                    .foregroundStyle(ready ? Color.pmBackground : .white)
                    .background(ready ? Color.pmAccent : next.fill, in: Capsule())
            }
        }
        .font(.system(size: 14, weight: .semibold))
    }

    private var review: some View {
        VStack(spacing: 10) {
            Text("\(setup.displayTitle)  ·  채점 결과")
                .font(.headline)
            HStack(spacing: 12) {
                ForEach(Side.allCases, id: \.self) { side in
                    let card = model.round[side]
                    VStack(spacing: 5) {
                        Text(side.playerLabel(setup.name(for: side)))
                            .font(.headline)
                            .foregroundStyle(side.tint)
                        Text(card.total.map(points) ?? "—")
                            .font(.system(size: 46, weight: .black, design: .rounded))
                        HStack {
                            Text("정확도  \(points(card.accuracy))")
                            Text("표현력  \(card.presentation.map(points) ?? "—")")
                        }
                        .font(.system(size: 16, weight: .bold))
                        Divider()
                        ForEach(Criterion.allCases, id: \.self) { criterion in
                            HStack {
                                Text(criterion.rawValue).foregroundStyle(.secondary)
                                Spacer()
                                Text(card.marks[criterion].map(points) ?? "—")
                            }
                            .font(.system(size: 13, weight: .medium))
                        }
                    }
                    .padding(.horizontal, 16)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(side.tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 20))
                }
            }
            .monospacedDigit()
            HStack {
                Button("점수 수정") { model.showingResults = false }
                    .frame(minWidth: 110, minHeight: 44)
                Spacer()
                Button {
                    do { try finish(model.round) }
                    catch { model.error = error.localizedDescription }
                } label: {
                    Label(finishTitle, systemImage: "checkmark")
                        .foregroundStyle(Color.pmBackground)
                        .frame(minWidth: 155, minHeight: 44)
                        .background(Color.pmAccent, in: Capsule())
                }
                .disabled(!model.round.isComplete)
            }
            .font(.system(size: 16, weight: .bold))
        }
        .padding(8)
    }
}
