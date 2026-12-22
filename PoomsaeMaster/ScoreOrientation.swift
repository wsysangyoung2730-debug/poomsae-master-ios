import SwiftUI
import UIKit

/// 단일 iPhone 창의 방향을 채점 세션에 맞춰 제한한다.
@MainActor
final class ScoreOrientation: NSObject, UIApplicationDelegate {
    static var allowed: UIInterfaceOrientationMask = .portrait

    func application(_ application: UIApplication,
                     supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        Self.allowed
    }

    static func apply(scoring: Bool) {
        allowed = scoring ? .landscape : .portrait
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }),
              let root = scene.keyWindow?.rootViewController else { return }
        root.setNeedsUpdateOfSupportedInterfaceOrientations()
        root.presentedViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: allowed)) { _ in
            // 윈도우 전환 중 거절되어도 LandscapePad가 가로 배치를 유지한다.
        }
    }
}

private struct ScoringOrientation: ViewModifier {
    @Environment(\.scenePhase) private var phase
    let scoring: Bool

    func body(content: Content) -> some View {
        content
            .onChange(of: scoring, initial: true) { _, active in
                ScoreOrientation.apply(scoring: active)
            }
            .onChange(of: phase) { _, phase in
                if phase == .active { ScoreOrientation.apply(scoring: scoring) }
            }
    }
}

extension View {
    func scoringOrientation(_ scoring: Bool) -> some View {
        modifier(ScoringOrientation(scoring: scoring))
    }
}

struct LandscapePad<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        GeometryReader { proxy in
            let rotated = proxy.size.width < proxy.size.height
            content()
                .frame(width: max(proxy.size.width, proxy.size.height),
                       height: min(proxy.size.width, proxy.size.height))
                .rotationEffect(.degrees(rotated ? 90 : 0))
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .background(Color.pmBackground.ignoresSafeArea())
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
    }
}
