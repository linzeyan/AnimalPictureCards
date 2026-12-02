import SwiftUI

enum Theme {
    static let background = Color(red: 1.0, green: 0.976, blue: 0.94)
    static let ink = Color(red: 0.24, green: 0.2, blue: 0.18)
    static let inkSoft = Color(red: 0.24, green: 0.2, blue: 0.18).opacity(0.6)

    // wild, sea and bird keep 1.0's land, sea and air colours: the app icon
    // (tools/make_icon.py) is drawn in them.
    static func tint(_ category: Category?) -> Color {
        switch category {
        case .farm: Color(red: 1.0, green: 0.94, blue: 0.66)
        case .wild: Color(red: 1.0, green: 0.89, blue: 0.74)
        case .sea: Color(red: 0.78, green: 0.92, blue: 1.0)
        case .bird: Color(red: 0.89, green: 0.87, blue: 1.0)
        case .insect: Color(red: 0.86, green: 0.95, blue: 0.76)
        case .reptile: Color(red: 0.78, green: 0.94, blue: 0.9)
        case nil: Color(red: 1.0, green: 0.93, blue: 0.82)
        }
    }

    static func accent(_ category: Category?) -> Color {
        switch category {
        case .farm: Color(red: 0.8, green: 0.56, blue: 0.0)
        case .wild: Color(red: 0.89, green: 0.55, blue: 0.2)
        case .sea: Color(red: 0.16, green: 0.55, blue: 0.85)
        case .bird: Color(red: 0.49, green: 0.42, blue: 0.9)
        case .insect: Color(red: 0.33, green: 0.6, blue: 0.18)
        case .reptile: Color(red: 0.07, green: 0.55, blue: 0.47)
        case nil: Color(red: 0.93, green: 0.45, blue: 0.36)
        }
    }
}

extension Category {
    var title: String {
        switch self {
        case .farm: "農場"
        case .wild: "野生"
        case .sea: "海洋"
        case .bird: "鳥類"
        case .insect: "蟲蟲"
        case .reptile: "爬蟲兩棲"
        }
    }

    /// One of the group's own animals, from Resources/Icons: a picture a child can
    /// match to the tiles below, where a leaf or a drop meant nothing.
    var iconFileName: String {
        switch self {
        case .farm: "1f42e.png"
        case .wild: "1f981.png"
        case .sea: "1f433.png"
        case .bird: "1f426.png"
        case .insect: "1f41e.png"
        case .reptile: "1f40a.png"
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
