import Foundation

enum PlaybackStep: String, Codable, CaseIterable, Identifiable, Sendable {
    case sound, chinese, english, japanese, portuguese

    var id: String { rawValue }

    /// A language is named in itself, the way a parent who speaks it looks for it.
    var label: String {
        switch self {
        case .sound: "動物叫聲"
        case .chinese: "中文"
        case .english: "English"
        case .japanese: "日本語"
        case .portuguese: "Português"
        }
    }

    var shortLabel: String {
        self == .sound ? "叫聲" : label
    }

    /// A picture from Resources/Icons. Each language shows the flag of the voice that
    /// speaks it (zh-TW, en-US, ja-JP, pt-BR); the call is a roaring lion, drawn in
    /// tools/icons/roar.svg because Noto's lion keeps its mouth shut.
    var iconFileName: String {
        switch self {
        case .sound: "roar.png"
        case .chinese: "1f1f9-1f1fc.png"
        case .english: "1f1fa-1f1f8.png"
        case .japanese: "1f1ef-1f1f5.png"
        case .portuguese: "1f1e7-1f1f7.png"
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
    /// Japanese and Portuguese start off: most families here want the call, Chinese
    /// and English, and a sequence of five is long for a small child to wait through.
    static let defaultSteps: [StepSetting] = PlaybackStep.allCases.map {
        StepSetting(step: $0, enabled: ![.japanese, .portuguese].contains($0))
    }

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

    /// Keeps the parent's order and switches. Steps the stored list lacks (saved by
    /// 1.0.0, before Japanese and Portuguese) are appended switched off, so every step
    /// always has a switch; a list with a step twice is unusable and falls back to the
    /// default.
    private static func decode(_ data: Data?) -> [StepSetting]? {
        guard let data, let stored = try? JSONDecoder().decode([StepSetting].self, from: data),
              Set(stored.map(\.step)).count == stored.count
        else { return nil }
        let missing = PlaybackStep.allCases.filter { step in !stored.contains { $0.step == step } }
        return stored + missing.map { StepSetting(step: $0, enabled: false) }
    }

    private func save() {
        defaults.set(try? JSONEncoder().encode(steps), forKey: key)
    }
}
