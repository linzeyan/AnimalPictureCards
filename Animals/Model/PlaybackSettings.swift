import Foundation

enum PlaybackStep: String, Codable, CaseIterable, Identifiable, Sendable {
    case sound, chinese, english

    var id: String { rawValue }

    var label: String {
        switch self {
        case .sound: "動物叫聲"
        case .chinese: "中文"
        case .english: "英文"
        }
    }

    var shortLabel: String {
        switch self {
        case .sound: "叫聲"
        case .chinese: "中"
        case .english: "EN"
        }
    }

    // Not "textformat.abc": under zh-Hant it renders as 甲乙丙 (SF Symbols localise).
    var symbol: String {
        switch self {
        case .sound: "pawprint.fill"
        case .chinese: "character.bubble.fill"
        case .english: "globe"
        }
    }
}

struct StepSetting: Codable, Equatable, Identifiable, Sendable {
    var step: PlaybackStep
    var enabled: Bool

    var id: PlaybackStep { step }
}

/// The parent's choice of what plays when an animal opens, in which order.
@MainActor
final class PlaybackSettings: ObservableObject {
    static let defaultSteps: [StepSetting] = PlaybackStep.allCases.map { StepSetting(step: $0, enabled: true) }

    @Published var steps: [StepSetting] {
        didSet { save() }
    }

    /// Off: a tap only plays, the grid stays in view (for rapid tap-and-listen play).
    @Published var opensCard: Bool {
        didSet { defaults.set(opensCard, forKey: opensCardKey) }
    }

    private let defaults: UserDefaults
    private let key = "playbackSteps"
    private let opensCardKey = "opensCard"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        steps = Self.decode(defaults.data(forKey: key)) ?? Self.defaultSteps
        opensCard = defaults.object(forKey: opensCardKey) as? Bool ?? true
    }

    var enabledSteps: [PlaybackStep] {
        steps.filter(\.enabled).map(\.step)
    }

    func toggle(_ step: PlaybackStep) {
        guard let index = steps.firstIndex(where: { $0.step == step }) else { return }
        steps[index].enabled.toggle()
    }

    func move(from source: IndexSet, to destination: Int) {
        steps.move(fromOffsets: source, toOffset: destination)
    }

    /// Accepts only a list holding every step exactly once; anything else falls back
    /// to the default instead of leaving a step impossible to turn back on.
    private static func decode(_ data: Data?) -> [StepSetting]? {
        guard let data, let steps = try? JSONDecoder().decode([StepSetting].self, from: data),
              Set(steps.map(\.step)) == Set(PlaybackStep.allCases), steps.count == PlaybackStep.allCases.count
        else { return nil }
        return steps
    }

    private func save() {
        defaults.set(try? JSONEncoder().encode(steps), forKey: key)
    }
}
