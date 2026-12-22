import SwiftUI

/// 양쪽 감점 키는 중앙 표현력 탭의 선택과 무관하게 각 선수만 수정한다.
struct AccuracyBank: View {
    let side: Side
    @Binding var card: Scorecard

    var body: some View {
        VStack(spacing: 5) {
            HStack(spacing: 4) {
                Text("정확도").font(.system(size: 13, weight: .medium))
                Spacer(minLength: 0)
                Text(points(card.accuracy)).font(.system(size: 20, weight: .heavy, design: .rounded))
            }
            .foregroundStyle(side.tint)
            .padding(.horizontal, 4)
            ForEach(Deduction.allCases, id: \.self) { kind in
                let count = card.deductions.filter { $0 == kind }.count
                HStack(spacing: 3) {
                    Button { card.deduct(kind) } label: {
                        Text("−" + points(kind.rawValue))
                            .font(.system(size: 31, weight: .bold, design: .rounded))
                            .minimumScaleFactor(0.58)
                            .padding(.horizontal, 3)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(side.fill.gradient, in: RoundedRectangle(cornerRadius: 13))
                    }
                    .disabled(card.accuracy == 0)
                    .accessibilityLabel("\(side.name) \(points(kind.rawValue))점 감점")
                    .accessibilityValue("\(count)회")
                    Button { card.undo(kind) } label: {
                        VStack(spacing: 2) {
                            Image(systemName: "arrow.uturn.backward")
                            Text("\(count)회")
                        }
                        .font(.system(size: 12, weight: .bold))
                        .frame(width: 44)
                        .frame(maxHeight: .infinity)
                        .background(side.tint.opacity(0.17), in: RoundedRectangle(cornerRadius: 12))
                    }
                    .disabled(count == 0)
                    .accessibilityLabel("\(side.name) \(points(kind.rawValue))점 감점 한 번 취소")
                }
            }
            Button {
                card.confirmNoDeduction(!card.confirmedNoDeduction)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: card.accuracyReviewed ? "checkmark.circle.fill" : "circle")
                    Text(card.deductions.isEmpty ? "감점 없음" : "감점 \(card.deductions.count)회")
                }
                .font(.system(size: 14, weight: .semibold))
                .minimumScaleFactor(0.65)
                .foregroundStyle(card.accuracyReviewed ? Color.pmAccent : .white)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Color.pmPanel, in: RoundedRectangle(cornerRadius: 12))
            }
            .disabled(!card.deductions.isEmpty)
            .accessibilityLabel("\(side.name) " + (card.deductions.isEmpty ? "감점 없음" : "감점 \(card.deductions.count)회"))
            .accessibilityValue(card.accuracyReviewed ? "확인됨" : "미확인")
        }
        .monospacedDigit()
        .sensoryFeedback(.impact(weight: .medium), trigger: card.deductions)
    }
}

struct PresentationPad: View {
    @Binding var round: PracticeRound
    @Binding var selected: Side

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 5) {
                ForEach(Side.allCases, id: \.self) { side in
                    let active = selected == side
                    Button { selected = side } label: {
                        HStack(spacing: 5) {
                            Text("\(side.label) 표현력")
                            Text(round[side].presentation.map(points) ?? "\(3 - round[side].missing.count)/3")
                                .monospacedDigit()
                        }
                        .font(.system(size: 15, weight: .bold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(active ? .white : side.tint)
                        .background(active ? side.fill : Color.pmPanel, in: RoundedRectangle(cornerRadius: 12))
                    }
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            ForEach(Criterion.allCases, id: \.self) { criterion in
                MarkScale(criterion: criterion, side: selected, card: $round[selected])
            }
        }
    }
}

private struct MarkScale: View {
    let criterion: Criterion
    let side: Side
    @Binding var card: Scorecard
    private var mark: Int? { card.marks[criterion] }

    var body: some View {
        VStack(spacing: 2) {
            HStack {
                Text(criterion.rawValue)
                if criterion == .rhythm {
                    Text("강유 · 완급 · 리듬").foregroundStyle(.secondary)
                }
                Spacer()
                Text(mark.map(points) ?? "미입력").foregroundStyle(side.tint)
            }
            .font(.system(size: 12, weight: .semibold))
            .padding(.horizontal, 2)
            GeometryReader { size in
                HStack(spacing: 0) {
                    ForEach(Scorecard.markRange.reversed(), id: \.self) { value in
                        let active = value == mark
                        Text(points(value))
                            .font(.system(size: min(16, size.size.width / 24), weight: active ? .black : .semibold, design: .rounded))
                            .monospacedDigit()
                            .minimumScaleFactor(0.72)
                            .foregroundStyle(active ? .white : .white.opacity(0.88))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(active ? side.fill : Color.white.opacity(0.12 - Double(20 - value) * 0.007),
                                        in: RoundedRectangle(cornerRadius: 7))
                            .padding(.horizontal, 0.7)
                    }
                }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                    let index = Int(drag.location.x / max(size.size.width, 1) * 11)
                    card.setMark(20 - min(10, max(0, index)), for: criterion)
                })
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(side.name) \(criterion.rawValue)")
        .accessibilityValue(mark.map(points) ?? "미입력")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: card.setMark(min(20, (mark ?? 9) + 1), for: criterion)
            case .decrement: card.setMark(max(10, (mark ?? 21) - 1), for: criterion)
            @unknown default: break
            }
        }
        .accessibilityAction(named: "점수 지우기") { card.setMark(nil, for: criterion) }
        .sensoryFeedback(.selection, trigger: mark)
    }
}
