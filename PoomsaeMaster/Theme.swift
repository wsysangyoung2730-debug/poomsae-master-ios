import SwiftUI

extension Color {
    static let pmBackground = Color(red: 0.036, green: 0.052, blue: 0.086)
    static let pmPanel = Color(red: 0.085, green: 0.112, blue: 0.163)
    static let pmAccent = Color(red: 0.78, green: 1.0, blue: 0.32)
}

extension Side {
    var tint: Color {
        self == .blue ? Color(red: 0.25, green: 0.62, blue: 1) : Color(red: 1, green: 0.36, blue: 0.4)
    }

    var fill: Color {
        self == .blue ? Color(red: 0.03, green: 0.32, blue: 0.88) : Color(red: 0.81, green: 0.09, blue: 0.21)
    }

    func playerLabel(_ player: String) -> String {
        player == name ? name : "\(label) · \(player)"
    }

    var label: String { self == .blue ? "청" : "홍" }
}

func points(_ tenths: Int) -> String {
    "\(tenths / 10).\(tenths % 10)"
}
