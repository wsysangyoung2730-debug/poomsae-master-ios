import SwiftUI

@main
struct PoomsaeMasterApp: App {
    @UIApplicationDelegateAdaptor(ScoreOrientation.self) private var orientation

    var body: some Scene {
        WindowGroup {
            ScoreWorkspace()
                .preferredColorScheme(.dark)
                .tint(.pmAccent)
        }
    }
}

private struct ScoreWorkspace: View {
    private enum Tab { case home, library }

    @StateObject private var library = ScoreLibrary()
    @State private var tab = Tab.home
    @State private var match: MatchSetup?
    @State private var settings: MatchSetup?
    @State private var pendingMatch: MatchSetup?

    var body: some View {
        ZStack {
            tabs
                .opacity(match == nil ? 1 : 0)
                .allowsHitTesting(match == nil)
                .accessibilityHidden(match != nil)
            if let match {
                PracticeScoreView(setup: match, exit: { self.match = nil }) { round in
                    try library.save(ScoreRecord(id: match.id, title: match.displayTitle,
                                                 blueName: match.name(for: .blue),
                                                 redName: match.name(for: .red),
                                                 poomsae: match.poomsae, round: round,
                                                 folderID: match.folderID))
                    self.match = nil
                }
                .id(match.id)
            }
        }
        .sheet(item: $settings, onDismiss: {
            if let pendingMatch {
                self.pendingMatch = nil
                match = pendingMatch
            }
        }) { draft in
            MatchSettingsView(library: library, setup: draft) { value in
                pendingMatch = value
                settings = nil
            }
        }
        .scoringOrientation(match != nil)
    }

    private var tabs: some View {
        TabView(selection: $tab) {
            ScoreHomeView(library: library, connected: false, devices: nil,
                          showLibrary: { tab = .library }, start: { match = $0 }, send: nil)
                .tag(Tab.home)
                .tabItem { Label("채점", systemImage: "rectangle.split.3x1.fill") }
            ScoreLibraryView(library: library, start: { folder in
                var draft = MatchSetup()
                draft.folderID = folder
                settings = draft
            }, send: nil)
            .tag(Tab.library)
            .tabItem { Label("보관함", systemImage: "folder.fill") }
        }
    }
}
