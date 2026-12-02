import Foundation

enum PlaybackStep: String, Codable, CaseIterable, Identifiable, Sendable {
    case sound, chinese, english, japanese, portuguese, french, spanish, korean

    var id: String { rawValue }

    /// A language is named in itself, the way a parent who speaks it looks for it.
    var label: String {
        switch self {
        case .sound: "動物叫聲"
        case .chinese: "中文"
        case .english: "English"
        case .japanese: "日本語"
        case .portuguese: "Português"
        case .french: "Français"
        case .spanish: "Español"
        case .korean: "한국어"
        }
    }

    var shortLabel: String {
        self == .sound ? "叫聲" : label
    }

    /// A picture from Resources/Icons. Each language shows the flag of the voice that
    /// speaks it (zh-TW, en-US, ja-JP, pt-BR, fr-FR, es-ES, ko-KR); the call is a roaring lion, drawn in
    /// tools/icons/roar.svg because Noto's lion keeps its mouth shut.
    var iconFileName: String {
        switch self {
        case .sound: "roar.png"
        case .chinese: "1f1f9-1f1fc.png"
        case .english: "1f1fa-1f1f8.png"
        case .japanese: "1f1ef-1f1f5.png"
        case .portuguese: "1f1e7-1f1f7.png"
        case .french: "1f1eb-1f1f7.png"
        case .spanish: "1f1ea-1f1f8.png"
        case .korean: "1f1f0-1f1f7.png"
        }
    }
}

/// `shown` puts the step's switch on the home screen; a hidden step never plays, so
/// a family that never uses Korean doesn't see or hear it. `enabled` is the switch.
struct StepSetting: Codable, Equatable, Identifiable, Sendable {
    var step: PlaybackStep
    var enabled: Bool
    var shown: Bool

    var id: PlaybackStep { step }

    init(step: PlaybackStep, enabled: Bool, shown: Bool) {
        self.step = step
        self.enabled = enabled
        self.shown = shown
    }

    /// 1.0 and 1.1 saved no `shown`: every step they saved had its switch on the home
    /// screen, so it stays there.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        step = try container.decode(PlaybackStep.self, forKey: .step)
        enabled = try container.decode(Bool.self, forKey: .enabled)
        shown = try container.decodeIfPresent(Bool.self, forKey: .shown) ?? true
    }
}

/// The parent's choice of what plays when an animal opens, in which order.
@MainActor
final class PlaybackSettings: ObservableObject {
    /// Only the call, Chinese and English start shown: most families here want those,
    /// and eight languages in a row is long for a small child to wait through.
    static let defaultSteps: [StepSetting] = PlaybackStep.allCases.map {
        let everyday = [.sound, .chinese, .english].contains($0)
        return StepSetting(step: $0, enabled: everyday, shown: everyday)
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
        steps.filter { $0.shown && $0.enabled }.map(\.step)
    }

    var shownSteps: [StepSetting] {
        steps.filter(\.shown)
    }

    func toggle(_ step: PlaybackStep) {
        guard let index = steps.firstIndex(where: { $0.step == step }) else { return }
        steps[index].enabled.toggle()
    }

    /// Showing a language also switches it on: the parent shows it to hear it.
    func setShown(_ step: PlaybackStep, _ shown: Bool) {
        guard let index = steps.firstIndex(where: { $0.step == step }) else { return }
        steps[index].shown = shown
        if shown { steps[index].enabled = true }
    }

    func move(from source: IndexSet, to destination: Int) {
        steps.move(fromOffsets: source, toOffset: destination)
    }

    /// Keeps the parent's order and switches. Steps the stored list lacks (languages
    /// added since it was saved) are appended hidden and off, so every step always has
    /// a row in Settings; a list with a step twice is unusable and falls back to the
    /// default.
    private static func decode(_ data: Data?) -> [StepSetting]? {
        guard let data, let stored = try? JSONDecoder().decode([StepSetting].self, from: data),
              Set(stored.map(\.step)).count == stored.count
        else { return nil }
        let missing = PlaybackStep.allCases.filter { step in !stored.contains { $0.step == step } }
        return stored + missing.map { StepSetting(step: $0, enabled: false, shown: false) }
    }

    private func save() {
        defaults.set(try? JSONEncoder().encode(steps), forKey: key)
    }
}
