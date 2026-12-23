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
    private enum Tab { case home, library, devices }

    @StateObject private var library = ScoreLibrary()
    @StateObject private var link = DeviceLink()
    @Environment(\.scenePhase) private var scenePhase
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
        .onAppear {
            link.receive = { [library] record in
                try library.save(record)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { link.disconnect() }
        }
        .scoringOrientation(match != nil)
    }

    private func share(_ record: ScoreRecord) {
        link.prepareToSend(record)
        tab = .devices
    }

    private var requestCount: Int {
        if case .invited = link.phase { return 1 }
        return link.incoming == nil ? 0 : 1
    }

    private var tabs: some View {
        TabView(selection: $tab) {
            ScoreHomeView(library: library, connected: link.isConnected, devices: { tab = .devices },
                          showLibrary: { tab = .library }, start: { match = $0 }, send: share)
                .tag(Tab.home)
                .tabItem { Label("채점", systemImage: "rectangle.split.3x1.fill") }
            ScoreLibraryView(library: library, start: { folder in
                var draft = MatchSetup()
                draft.folderID = folder
                settings = draft
            }, send: share)
            .tag(Tab.library)
            .tabItem { Label("보관함", systemImage: "folder.fill") }
            DeviceLinkView(link: link, library: library)
                .tag(Tab.devices)
                .tabItem { Label("기기 연결", systemImage: "antenna.radiowaves.left.and.right") }
                .badge(requestCount)
        }
    }
}
