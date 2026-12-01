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
    private let dog = Animal(id: "dog", habitat: .land, zh: "狗", zhuyin: ["ㄍㄡˇ"], en: "Dog", emoji: "🐶")
    private let cat = Animal(id: "cat", habitat: .land, zh: "貓", zhuyin: ["ㄇㄠ"], en: "Cat", emoji: "🐱")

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

    func testDefaultsToEverythingOnInSoundChineseEnglishOrder() {
        let settings = PlaybackSettings(defaults: defaults)
        XCTAssertEqual(settings.enabledSteps, [.sound, .chinese, .english])
    }

    /// The parent sets this once; it has to survive relaunching the app.
    func testOrderAndSwitchesPersist() {
        let settings = PlaybackSettings(defaults: defaults)
        settings.move(from: [2], to: 0)
        settings.toggle(.sound)
        let reloaded = PlaybackSettings(defaults: defaults)
        XCTAssertEqual(reloaded.steps.map(\.step), [.english, .sound, .chinese])
        XCTAssertEqual(reloaded.enabledSteps, [.english, .chinese])
    }

    func testOpensCardDefaultsOnAndPersists() {
        XCTAssertTrue(PlaybackSettings(defaults: defaults).opensCard)
        PlaybackSettings(defaults: defaults).opensCard = false
        XCTAssertFalse(PlaybackSettings(defaults: defaults).opensCard)
    }

    /// A stored list missing a step would leave no switch to turn it back on.
    func testIncompleteStoredListFallsBackToDefault() throws {
        let partial = [StepSetting(step: .chinese, enabled: true)]
        defaults.set(try JSONEncoder().encode(partial), forKey: "playbackSteps")
        XCTAssertEqual(PlaybackSettings(defaults: defaults).steps, PlaybackSettings.defaultSteps)
    }
}
