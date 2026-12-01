import SwiftUI

enum Theme {
    static let background = Color(red: 1.0, green: 0.976, blue: 0.94)
    static let ink = Color(red: 0.24, green: 0.2, blue: 0.18)
    static let inkSoft = Color(red: 0.24, green: 0.2, blue: 0.18).opacity(0.6)

    static func tint(_ habitat: Habitat?) -> Color {
        switch habitat {
        case .land: Color(red: 1.0, green: 0.89, blue: 0.74)
        case .sea: Color(red: 0.78, green: 0.92, blue: 1.0)
        case .air: Color(red: 0.89, green: 0.87, blue: 1.0)
        case nil: Color(red: 1.0, green: 0.93, blue: 0.82)
        }
    }

    static func accent(_ habitat: Habitat?) -> Color {
        switch habitat {
        case .land: Color(red: 0.89, green: 0.55, blue: 0.2)
        case .sea: Color(red: 0.16, green: 0.55, blue: 0.85)
        case .air: Color(red: 0.49, green: 0.42, blue: 0.9)
        case nil: Color(red: 0.93, green: 0.45, blue: 0.36)
        }
    }
}

extension Habitat {
    var title: String {
        switch self {
        case .land: "陸地"
        case .sea: "海洋"
        case .air: "天空"
        }
    }

    var symbol: String {
        switch self {
        case .land: "leaf.fill"
        case .sea: "drop.fill"
        case .air: "cloud.fill"
        }
    }
}

/// A soft press that scales down, for big touch targets aimed at small fingers.
struct SquishButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}
