import SwiftUI

struct ScoreHomeView: View {
    @ObservedObject var library: ScoreLibrary
    let connected: Bool
    let devices: (() -> Void)?
    let showLibrary: () -> Void
    let start: (MatchSetup) -> Void
    let send: ((ScoreRecord) -> Void)?

    private let quickPoomsae = MatchSetup().poomsae
    @State private var showingSettings = false
    @State private var pendingMatch: MatchSetup?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    brand
                    VStack(spacing: 12) {
                        Button { start(MatchSetup()) } label: {
                            MatchBanner(poomsae: quickPoomsae)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("새 채점, 청 선수 대 홍 선수, \(quickPoomsae)")
                        .accessibilityHint("가로 화면에서 채점을 시작합니다.")

                        shortcuts
                    }
                    recent
                    NavigationLink {
                        PrivacyAndSupportView()
                            .toolbar(.visible, for: .navigationBar)
                    } label: {
                        Label("개인정보 처리방침 및 지원", systemImage: "hand.raised")
                            .font(.subheadline)
                            .frame(minHeight: 44)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 28)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(Color.pmBackground.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
        .tint(.pmAccent)
        .sheet(isPresented: $showingSettings, onDismiss: {
            // 설정 시트의 세로 전환이 끝난 뒤 가로 채점기를 연다.
            if let match = pendingMatch {
                pendingMatch = nil
                start(match)
            }
        }) {
            MatchSettingsView(library: library, setup: MatchSetup()) { match in
                pendingMatch = match
                showingSettings = false
            }
        }
    }

    private var brand: some View {
        HStack(spacing: 9) {
            HStack(spacing: 3) {
                Rectangle().frame(width: 9)
                Rectangle().frame(width: 5)
            }
            .frame(height: 22)
            .transformEffect(CGAffineTransform(a: 1, b: 0, c: -0.32, d: 1, tx: 3.5, ty: 0))
            .foregroundStyle(Color.pmAccent)
            .padding(.horizontal, 3)
            .accessibilityHidden(true)

            Text("품새 마스터")
                .font(.title2.weight(.heavy))
                .lineLimit(1).minimumScaleFactor(0.68)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            if let devices {
                Button(action: devices) {
                    ViewThatFits(in: .horizontal) {
                        Label(connected ? "연결됨" : "기기 연결", systemImage: "antenna.radiowaves.left.and.right")
                            .fixedSize()
                        Image(systemName: "antenna.radiowaves.left.and.right")
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(connected ? Color.pmAccent : .white)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 9)
                    .background(connected ? Color.pmAccent.opacity(0.12) : Color.pmPanel, in: Capsule())
                    .frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityLabel(connected ? "연결된 기기 관리" : "기기 연결")
            }
        }
    }

    private var shortcuts: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            Button { showingSettings = true } label: {
                shortcut("경기 설정", icon: "slider.horizontal.3")
            }
            NavigationLink {
                ScoringGuide()
                    .navigationTitle("채점 기준").navigationBarTitleDisplayMode(.inline)
                    .toolbar(.visible, for: .navigationBar)
            } label: {
                shortcut("채점 기준", icon: "book.closed")
            }
        }
        .buttonStyle(.plain)
    }

    private func shortcut(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Color.pmPanel, in: RoundedRectangle(cornerRadius: 16))
            .contentShape(Rectangle())
    }

    private var recent: some View {
        VStack(spacing: 10) {
            HStack {
                Text("최근 기록").font(.title3.bold()).accessibilityAddTraits(.isHeader)
                Spacer()
                Button(action: showLibrary) {
                    HStack(spacing: 4) {
                        Text("전체 보기").font(.subheadline.weight(.semibold))
                        Image(systemName: "chevron.right").font(.caption.bold())
                    }
                    .frame(minHeight: 44)
                }
            }
            if library.records.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: library.loadError == nil ? "tray" : "exclamationmark.triangle")
                        .font(.title).foregroundStyle(.secondary)
                    Text(library.loadError ?? "저장한 기록이 없어요").font(.headline)
                    if library.loadError != nil {
                        Button("다시 불러오기") { library.reload() }.frame(minHeight: 44)
                    } else {
                        Text("채점을 마치면 여기에서 결과를 다시 볼 수 있어요.")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .multilineTextAlignment(.center)
                .padding(.vertical, 28).padding(.horizontal, 14)
                .frame(maxWidth: .infinity)
                .background(Color.pmPanel.opacity(0.55), in: RoundedRectangle(cornerRadius: 20))
                .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(.white.opacity(0.08)))
            } else {
                ForEach(library.records.prefix(3)) { record in
                    NavigationLink {
                        RecordDetailView(record: record, send: send)
                            .toolbar(.visible, for: .navigationBar)
                    } label: {
                        recentRow(record)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func recentRow(_ record: ScoreRecord) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(record.title).font(.headline).lineLimit(1)
                Spacer()
                Text(record.date, format: .dateTime.month().day().hour().minute())
                    .font(.caption).foregroundStyle(.secondary)
                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
            }
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 16))
            layout {
                ForEach(Side.allCases, id: \.self) { side in
                    HStack(spacing: 6) {
                        Capsule().fill(side.tint).frame(width: 4, height: 17)
                        Text(record.name(for: side)).font(.subheadline).lineLimit(1)
                        Spacer(minLength: 2)
                        Text(record.round[side].total.map(points) ?? "—")
                            .font(.system(.headline, design: .rounded, weight: .bold))
                            .monospacedDigit().fixedSize()
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(side.playerLabel(record.name(for: side))), \(record.round[side].total.map(points) ?? "—")점")
                }
            }
        }
        .padding(16)
        .background(Color.pmPanel, in: RoundedRectangle(cornerRadius: 18))
    }
}

private struct MatchBanner: View {
    let poomsae: String
    @ScaledMetric(relativeTo: .largeTitle) private var graphicHeight: CGFloat = 174

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                MatchArtwork()
                HStack(spacing: 0) {
                    Text("청").frame(maxWidth: .infinity)
                    Text("VS")
                        .font(.system(size: 22, weight: .black, design: .rounded).italic())
                        .frame(width: 46)
                    Text("홍").frame(maxWidth: .infinity)
                }
                .font(.system(size: 48, weight: .black))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.22), radius: 8, y: 3)
            }
            .frame(height: min(210, max(150, graphicHeight)))

            HStack(spacing: 10) {
                Text("새 채점").font(.title3.weight(.heavy))
                Text(poomsae).font(.subheadline.bold()).opacity(0.68)
                Spacer(minLength: 0)
                Image(systemName: "arrow.right").font(.title3.bold())
            }
            .lineLimit(1).minimumScaleFactor(0.65)
            .foregroundStyle(Color.pmBackground)
            .padding(.horizontal, 20).padding(.vertical, 17)
            .background(Color.pmAccent)
        }
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .contentShape(Rectangle())
    }
}

/// 폭에 맞춰 두 코트와 중앙 사선을 함께 그려 작은 화면에서도 경계가 맞물린다.
private struct MatchArtwork: View {
    var body: some View {
        ZStack {
            Color.pmBackground
            ForEach(Side.allCases, id: \.self) { side in
                ZStack(alignment: .leading) {
                    Canvas { context, size in
                        let w = size.width, h = size.height
                        let tilt = h * 0.30
                        let edge = w / 2 - 24 + tilt / 2
                        func stripe(_ right: CGFloat, width: CGFloat) -> Path {
                            Path { path in
                                path.move(to: CGPoint(x: right - width, y: 0))
                                path.addLine(to: CGPoint(x: right, y: 0))
                                path.addLine(to: CGPoint(x: right - tilt, y: h))
                                path.addLine(to: CGPoint(x: right - width - tilt, y: h))
                                path.closeSubpath()
                            }
                        }
                        let colors: [Color] = side == .blue
                            ? [Color(red: 0.10, green: 0.45, blue: 1), Color(red: 0.04, green: 0.16, blue: 0.64)]
                            : [Color(red: 1, green: 0.23, blue: 0.31), Color(red: 0.68, green: 0.04, blue: 0.17)]
                        context.fill(stripe(edge, width: w), with: .linearGradient(
                            Gradient(colors: colors), startPoint: .zero, endPoint: CGPoint(x: edge, y: h)
                        ))
                        context.fill(stripe(edge - 6, width: 3), with: .color(.white.opacity(0.5)))
                        context.fill(stripe(edge - 12, width: 14), with: .color(.white.opacity(0.1)))
                        context.fill(stripe(edge * 0.42, width: 28), with: .color(.white.opacity(0.09)))
                    }
                    Image(systemName: "figure.martial.arts")
                        .resizable().scaledToFit()
                        .foregroundStyle(.white.opacity(0.14))
                        .frame(maxWidth: 150)
                        .scaleEffect(x: 1.2, y: side == .blue ? 1.2 : -1.2)
                        .offset(x: -28)
                }
                .rotationEffect(.degrees(side == .blue ? 0 : 180))
            }
        }
        .clipped()
    }
}
