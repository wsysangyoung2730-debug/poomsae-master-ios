import SwiftUI

private func points(_ tenths: Int) -> String {
    "\(tenths / 10).\(tenths % 10)"
}

private extension Side {
    var tint: Color { self == .blue ? .blue : .red }
}

@MainActor
private final class PracticeSession: ObservableObject {
    @Published var round = PracticeRound()
    @Published var selected = Side.blue
    @Published var confirmingReset = false
    @Published var showingResults = false

    func reset() {
        round = PracticeRound()
        selected = .blue
    }
}

struct PracticeScoreView: View {
    @StateObject private var model = PracticeSession()
    @Environment(\.verticalSizeClass) private var height
    @Environment(\.dynamicTypeSize) private var typeSize

    private var card: Scorecard { model.round[model.selected] }

    var body: some View {
        Group {
            if height == .compact && !typeSize.isAccessibilitySize {
                HStack(spacing: 0) {
                    ScrollView {
                        VStack(spacing: 12) {
                            scoreboard
                            action
                        }
                        .padding(.vertical, 8)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .padding(.leading)
                    .frame(maxWidth: 275)
                    editor
                }
            } else {
                VStack(spacing: 0) {
                    if !typeSize.isAccessibilitySize {
                        scoreboard.padding(.horizontal).padding(.top, 8)
                    }
                    editor
                }
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("공인품새 연습")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                NavigationLink {
                    ScoringGuide().navigationTitle("채점 기준")
                } label: {
                    Label("채점 기준", systemImage: "questionmark.circle")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("초기화") { model.confirmingReset = true }
                    .disabled(!model.round.hasInput)
                    .confirmationDialog("두 선수의 채점을 모두 지울까요?",
                                        isPresented: $model.confirmingReset, titleVisibility: .visible) {
                        Button("모두 지우기", role: .destructive) {
                            model.reset()
                        }
                        Button("취소", role: .cancel) {}
                    }
            }
        }
        .sheet(isPresented: $model.showingResults) {
            NavigationStack {
                PracticeResults(round: model.round)
            }
        }
    }

    private var scoreboard: some View {
        let layout = typeSize.isAccessibilitySize || height == .compact
            ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            ForEach(Side.allCases, id: \.self) { side in
                let active = model.selected == side
                let value = model.round[side].total
                Button {
                    model.selected = side
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(side.name).font(.headline)
                            Spacer(minLength: 2)
                            Image(systemName: active ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(side.tint)
                        }
                        Text(value.map { points($0) + "점" } ?? "미완료")
                            .font(.title2.bold())
                            .monospacedDigit()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(active ? side.tint.opacity(0.12) : Color(.secondarySystemGroupedBackground),
                                in: RoundedRectangle(cornerRadius: 18))
                    .overlay {
                        RoundedRectangle(cornerRadius: 18)
                            .strokeBorder(side.tint, lineWidth: active ? 2 : 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(side.name)
                .accessibilityValue(value.map { points($0) + "점" } ?? "채점 미완료")
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }
    }

    private var editor: some View {
        Form {
            if typeSize.isAccessibilitySize {
                Section { scoreboard }
            }

            Section {
                HStack(spacing: 12) {
                    ForEach(Deduction.allCases, id: \.self) { deduction in
                        let count = card.deductions.filter { $0 == deduction }.count
                        Button {
                            model.round[model.selected].deduct(deduction)
                        } label: {
                            VStack(spacing: 4) {
                                Text("−" + points(deduction.rawValue))
                                    .font(.title.bold())
                                Text("\(count)회").font(.subheadline)
                            }
                            .monospacedDigit()
                            .frame(maxWidth: .infinity, minHeight: 60)
                        }
                        .buttonStyle(.bordered)
                        .disabled(card.accuracy == 0)
                        .accessibilityLabel("\(model.selected.name) \(points(deduction.rawValue))점 감점")
                        .accessibilityValue("\(count)회")
                    }
                }

                if let last = card.deductions.last {
                    Button {
                        model.round[model.selected].undoLastDeduction()
                    } label: {
                        Label("마지막 감점 취소 (−\(points(last.rawValue)))",
                              systemImage: "arrow.uturn.backward")
                    }
                    .frame(minHeight: 44)
                } else {
                    Toggle("감점 없음 확인", isOn: Binding(
                        get: { card.confirmedNoDeduction },
                        set: { model.round[model.selected].confirmNoDeduction($0) }
                    ))
                    .frame(minHeight: 44)
                }
            } header: {
                scoreHeader("정확도", points(card.accuracy) + " / 4.0")
            }

            Section {
                ForEach(Criterion.allCases, id: \.self) { criterion in
                    Picker(criterion.rawValue, selection: Binding(
                        get: { card.marks[criterion] },
                        set: { model.round[model.selected].setMark($0, for: criterion) }
                    )) {
                        Text("미입력").tag(Int?.none)
                        ForEach(Scorecard.markRange.reversed(), id: \.self) { mark in
                            Text(points(mark)).tag(Optional(mark))
                        }
                    }
                    .pickerStyle(.menu)
                    .frame(minHeight: 44)
                }
            } header: {
                scoreHeader("표현력", card.presentation.map { points($0) + " / 6.0" } ?? "남은 항목 \(card.missing.count)개")
            } footer: {
                if !card.accuracyReviewed {
                    Text("실수가 없었다면 ‘감점 없음 확인’을 켜 주세요.")
                }
            }

            if height != .compact || typeSize.isAccessibilitySize {
                Section {
                    action.listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                }
            }
        }
        .listSectionSpacing(16)
        .tint(model.selected.tint)
    }

    private func scoreHeader(_ category: String, _ value: String) -> some View {
        HStack {
            Text("\(model.selected.name) \(category)")
            Spacer()
            Text(value).monospacedDigit()
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(.primary)
        .textCase(nil)
    }

    private var actionTitle: String {
        if model.round.isComplete { return "연습 결과 보기" }
        if !card.accuracyReviewed { return "정확도 확인 필요" }
        if !card.missing.isEmpty { return "표현력 \(card.missing.count)개 미입력" }
        return "\(model.selected.other.name) 채점하기"
    }

    private var action: some View {
        Button {
            if model.round.isComplete {
                model.showingResults = true
            } else {
                model.selected = model.selected.other
            }
        } label: {
            Text(actionTitle)
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.borderedProminent)
        .tint(model.round.isComplete ? Color.accentColor : model.selected.other.tint)
        .disabled(card.total == nil)
    }
}

private struct PracticeResults: View {
    let round: PracticeRound
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            ForEach(Side.allCases, id: \.self) { side in
                let card = round[side]
                Section {
                    LabeledContent("정확도", value: points(card.accuracy))
                    LabeledContent("표현력", value: card.presentation.map(points) ?? "미입력")
                    LabeledContent("합계", value: card.total.map(points) ?? "미완료")
                        .font(.title2.bold())
                } header: {
                    Text(side.name).font(.headline).foregroundStyle(side.tint)
                }
            }
            Text("한 심판의 연습 점수입니다. 본부로 전송되지 않으며 앱을 종료하면 사라집니다.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .monospacedDigit()
        .navigationTitle("연습 결과")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("닫기") { dismiss() }
            }
        }
    }
}
