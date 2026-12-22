import SwiftUI

@main
struct PoomsaeMasterApp: App {
    @UIApplicationDelegateAdaptor(ScoreOrientation.self) private var orientation

    var body: some Scene {
        WindowGroup {
            PracticeHome()
                .preferredColorScheme(.dark)
        }
    }
}

private struct PracticeHome: View {
    @State private var match: MatchSetup?

    var body: some View {
        ZStack {
            if let match {
                PracticeScoreView(setup: match, exit: { self.match = nil },
                                  finish: { _ in self.match = nil }, finishTitle: "연습 종료")
            } else {
                NavigationStack {
                    VStack(spacing: 24) {
                        Text("청  /  홍").font(.largeTitle.bold())
                        Button("새 채점") { match = MatchSetup() }
                            .buttonStyle(.borderedProminent)
                        NavigationLink("채점 기준") { ScoringGuide() }
                    }
                    .navigationTitle("품새 마스터")
                }
            }
        }
        .scoringOrientation(match != nil)
    }
}
