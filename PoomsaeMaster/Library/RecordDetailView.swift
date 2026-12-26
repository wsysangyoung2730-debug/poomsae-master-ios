import SwiftUI

struct RecordDetailView: View {
    let record: ScoreRecord
    let send: ((ScoreRecord) -> Void)?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(record.poomsae)
                        .font(.subheadline.bold()).foregroundStyle(Color.pmAccent)
                    Text(record.title).font(.title.bold())
                    Text(record.date, format: .dateTime.year().month().day().hour().minute())
                        .font(.subheadline).foregroundStyle(.secondary)
                }

                HStack(alignment: .top, spacing: 10) {
                    ForEach(Side.allCases, id: \.self) { side in
                        scoreTile(side)
                    }
                }
                VStack(spacing: 16) {
                    Grid(horizontalSpacing: 8, verticalSpacing: 12) {
                        GridRow {
                            Text("채점 항목").gridColumnAlignment(.leading)
                            Text("청").gridColumnAlignment(.trailing)
                            Text("홍").gridColumnAlignment(.trailing)
                        }
                        .font(.subheadline.bold()).foregroundStyle(.secondary)
                        Divider().gridCellUnsizedAxes(.horizontal)
                        scoreRow("정확도") { points($0.accuracy) }
                        ForEach(Deduction.allCases, id: \.self) { deduction in
                            scoreRow("−" + points(deduction.rawValue) + "점") { card in
                                "\(card.deductions.filter { $0 == deduction }.count)회"
                            }
                            .font(.subheadline).foregroundStyle(.secondary)
                        }
                        Divider().gridCellUnsizedAxes(.horizontal)
                        scoreRow("표현력") { $0.presentation.map(points) ?? "—" }
                        ForEach(Criterion.allCases, id: \.self) { criterion in
                            scoreRow(criterion.rawValue) { $0.marks[criterion].map(points) ?? "—" }
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                        Divider().gridCellUnsizedAxes(.horizontal)
                        scoreRow("합계") { $0.total.map(points) ?? "—" }
                            .bold().foregroundStyle(Color.pmAccent)
                    }
                    .monospacedDigit()
                }
                .padding(18)
                .background(Color.pmPanel, in: RoundedRectangle(cornerRadius: 20))

                if let send {
                    Button {
                        send(record)
                    } label: {
                        Label("기기로 전송", systemImage: "paperplane.fill")
                            .font(.headline).frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.pmAccent)
                    .foregroundStyle(Color.pmBackground)
                }
            }
            .padding(20)
        }
        .background(Color.pmBackground.ignoresSafeArea())
        .navigationTitle("채점 상세")
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(.dark)
    }

    private func scoreTile(_ side: Side) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Circle().fill(side.tint).frame(width: 10, height: 10)
                Text(side == .blue ? "청" : "홍").font(.subheadline.bold())
            }
            Text(record.round[side].total.map(points) ?? "—")
                .font(.system(.largeTitle, design: .rounded, weight: .heavy))
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.55)
            Text(record.playerNameBesideLabel(for: side)).font(.callout)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            LinearGradient(colors: [side.tint.opacity(0.28), Color.pmPanel],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 18)
        )
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(side.tint.opacity(0.4)))
        .accessibilityElement(children: .combine)
    }

    private func scoreRow(_ title: String, value: @escaping (Scorecard) -> String) -> some View {
        GridRow {
            Text(title).frame(maxWidth: .infinity, alignment: .leading)
            ForEach(Side.allCases, id: \.self) { side in
                Text(value(record.round[side]))
                    .frame(minWidth: 44, alignment: .trailing)
                    .accessibilityLabel("\(side.name) \(title) \(value(record.round[side]))")
            }
        }
    }
}
