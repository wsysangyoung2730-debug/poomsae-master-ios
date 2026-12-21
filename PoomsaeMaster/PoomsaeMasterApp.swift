import SwiftUI

@main
struct PoomsaeMasterApp: App {
    var body: some Scene {
        WindowGroup {
            NavigationStack {
                ScoringGuide()
                    .navigationTitle("품새 마스터")
            }
        }
    }
}
