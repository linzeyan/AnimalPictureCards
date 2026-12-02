import XCTest
@testable import Animals

/// Records what would have been heard. Steps listed in `held` suspend until `stop`,
/// like real audio, so a test can tap a second animal while the first is mid-word.
@MainActor
private final class FakePlayer: StepPlaying {
    var heard: [String] = []
    var missingSound: Set<String> = []
    var held: Set<String> = []
    private var pending: CheckedContinuation<Void, Never>?

    func canPlay(_ step: PlaybackStep, for animal: Animal) -> Bool {
        step != .sound || !missingSound.contains(animal.id)
    }

    func play(_ step: PlaybackStep, for animal: Animal) async {
        let name = "\(animal.id).\(step.rawValue)"
        heard.append(name)
        guard held.contains(name) else { return }
        await withCheckedContinuation { pending = $0 }
    }

    func stop() {
        pending?.resume()
        pending = nil
    }
}

@MainActor
final class PlaybackSequencerTests: XCTestCase {
    private let dog = Animal(id: "dog", category: .farm, zh: "狗", zhuyin: ["ㄍㄡˇ"], en: "Dog", ja: "いぬ", pt: "Cachorro",
                             fr: "Chien", es: "Perro", ko: "강아지", emoji: "🐶")
    private let cat = Animal(id: "cat", category: .farm, zh: "貓", zhuyin: ["ㄇㄠ"], en: "Cat", ja: "ねこ", pt: "Gato",
                             fr: "Chat", es: "Gato", ko: "고양이", emoji: "🐱")

    func testPlaysStepsInTheParentsOrder() async {
        let player = FakePlayer()
        let sequencer = PlaybackSequencer(player: player, gapNanoseconds: 0)
        await sequencer.play(dog, steps: [.english, .sound, .chinese]).value
        XCTAssertEqual(player.heard, ["dog.english", "dog.sound", "dog.chinese"])
    }

    func testAnimalWithoutASoundSkipsOnlyThatStep() async {
        let player = FakePlayer()
        player.missingSound = ["dog"]
        let sequencer = PlaybackSequencer(player: player, gapNanoseconds: 0)
        await sequencer.play(dog, steps: [.sound, .chinese, .english]).value
        XCTAssertEqual(player.heard, ["dog.chinese", "dog.english"])
    }

    /// A child taps the next animal before the first finishes: the first must go quiet
    /// at once and none of its remaining steps may play after the second starts.
    func testNewTapCutsOffThePreviousAnimal() async {
        let player = FakePlayer()
        player.held = ["dog.chinese"]
        let sequencer = PlaybackSequencer(player: player, gapNanoseconds: 0)
        let first = sequencer.play(dog, steps: [.chinese, .english])
        await Task.yield()
        XCTAssertEqual(player.heard, ["dog.chinese"])

        let second = sequencer.play(cat, steps: [.chinese, .english])
        await first.value
        await second.value
        XCTAssertEqual(player.heard, ["dog.chinese", "cat.chinese", "cat.english"])
    }

    func testStopEndsPlayback() async {
        let player = FakePlayer()
        player.held = ["dog.chinese"]
        let sequencer = PlaybackSequencer(player: player, gapNanoseconds: 0)
        let task = sequencer.play(dog, steps: [.chinese, .english])
        await Task.yield()
        sequencer.stop()
        await task.value
        XCTAssertEqual(player.heard, ["dog.chinese"])
    }
}

@MainActor
final class PlaybackSettingsTests: XCTestCase {
    private var defaults: UserDefaults!

    override func setUp() async throws {
        defaults = UserDefaults(suiteName: #function)
        defaults.removePersistentDomain(forName: #function)
    }

    private let otherLanguages: [PlaybackStep] = [.japanese, .portuguese, .french, .spanish, .korean]

    /// A new install shows and plays only the call, Chinese and English.
    func testDefaultsShowOnlySoundChineseEnglish() {
        let settings = PlaybackSettings(defaults: defaults)
        XCTAssertEqual(settings.steps.map(\.step), [.sound, .chinese, .english] + otherLanguages)
        XCTAssertEqual(settings.shownSteps.map(\.step), [.sound, .chinese, .english])
        XCTAssertEqual(settings.enabledSteps, [.sound, .chinese, .english])
    }

    /// The parent sets this once; it has to survive relaunching the app.
    func testOrderSwitchesAndVisibilityPersist() {
        let settings = PlaybackSettings(defaults: defaults)
        settings.move(from: [2], to: 0)
        settings.toggle(.sound)
        settings.setShown(.korean, true)
        let reloaded = PlaybackSettings(defaults: defaults)
        XCTAssertEqual(reloaded.steps.map(\.step), [.english, .sound, .chinese] + otherLanguages)
        XCTAssertEqual(reloaded.shownSteps.map(\.step), [.english, .sound, .chinese, .korean])
        XCTAssertEqual(reloaded.enabledSteps, [.english, .chinese, .korean])
    }

    /// Hidden means the child can't hear it: a language switched on and then hidden
    /// must go quiet, or the home screen would no longer explain what plays.
    func testHiddenStepNeverPlays() {
        let settings = PlaybackSettings(defaults: defaults)
        settings.setShown(.english, false)
        XCTAssertEqual(settings.enabledSteps, [.sound, .chinese])
        XCTAssertTrue(settings.steps.first { $0.step == .english }!.enabled, "the switch is kept for when it is shown again")
    }

    /// The parent shows a language to hear it; a shown-but-silent switch would look
    /// broken on the first tap.
    func testShowingALanguageSwitchesItOn() {
        let settings = PlaybackSettings(defaults: defaults)
        settings.setShown(.french, true)
        XCTAssertEqual(settings.enabledSteps, [.sound, .chinese, .english, .french])
    }

    func testOpensCardDefaultsOnAndPersists() {
        XCTAssertTrue(PlaybackSettings(defaults: defaults).opensCard)
        PlaybackSettings(defaults: defaults).opensCard = false
        XCTAssertFalse(PlaybackSettings(defaults: defaults).opensCard)
    }

    /// 1.0.0 saved three steps and no visibility, in this shape. Its users keep
    /// their order and switches, all three stay on the home screen (as they were), and
    /// the new languages arrive hidden at the end.
    func testListSavedBy1_0KeepsTheParentsChoiceAndGainsHiddenLanguages() throws {
        let saved = #"[{"step":"english","enabled":true},{"step":"sound","enabled":false},{"step":"chinese","enabled":true}]"#
        defaults.set(Data(saved.utf8), forKey: "playbackSteps")
        let settings = PlaybackSettings(defaults: defaults)
        XCTAssertEqual(settings.steps.map(\.step), [.english, .sound, .chinese] + otherLanguages)
        XCTAssertEqual(settings.shownSteps.map(\.step), [.english, .sound, .chinese])
        XCTAssertEqual(settings.enabledSteps, [.english, .chinese])
    }

    /// A stored list missing a step would leave no row to show it again.
    func testIncompleteStoredListGainsTheMissingRows() throws {
        let partial = [StepSetting(step: .chinese, enabled: true, shown: true)]
        defaults.set(try JSONEncoder().encode(partial), forKey: "playbackSteps")
        XCTAssertEqual(Set(PlaybackSettings(defaults: defaults).steps.map(\.step)), Set(PlaybackStep.allCases))
    }

    func testDuplicatedStoredListFallsBackToDefault() throws {
        let broken = [StepSetting(step: .chinese, enabled: true, shown: true),
                      StepSetting(step: .chinese, enabled: false, shown: true)]
        defaults.set(try JSONEncoder().encode(broken), forKey: "playbackSteps")
        XCTAssertEqual(PlaybackSettings(defaults: defaults).steps, PlaybackSettings.defaultSteps)
    }
}
