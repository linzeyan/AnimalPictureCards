import Foundation

/// Plays one step for one animal. `play` returns when the audio ends or `stop` is called.
@MainActor
protocol StepPlaying: AnyObject {
    func canPlay(_ step: PlaybackStep, for animal: Animal) -> Bool
    func play(_ step: PlaybackStep, for animal: Animal) async
    func stop()
}

/// Runs the enabled steps in the parent's order. A child taps fast and often: a new
/// tap must cut the previous animal off at once, never queue behind it.
@MainActor
final class PlaybackSequencer {
    private let player: StepPlaying
    private let gapNanoseconds: UInt64
    private var current: Task<Void, Never>?

    // Nanoseconds, not Duration: Task.sleep(for:) needs iOS 16 and the floor is 15.
    init(player: StepPlaying, gapNanoseconds: UInt64 = 350_000_000) {
        self.player = player
        self.gapNanoseconds = gapNanoseconds
    }

    @discardableResult
    func play(_ animal: Animal, steps: [PlaybackStep]) -> Task<Void, Never> {
        stop()
        let playable = steps.filter { player.canPlay($0, for: animal) }
        let task = Task { [player, gapNanoseconds] in
            for (index, step) in playable.enumerated() {
                if Task.isCancelled { return }
                if index > 0 {
                    // try? on purpose: cancellation is checked right after the sleep.
                    try? await Task.sleep(nanoseconds: gapNanoseconds)
                    if Task.isCancelled { return }
                }
                await player.play(step, for: animal)
            }
        }
        current = task
        return task
    }

    func stop() {
        current?.cancel()
        current = nil
        player.stop()
    }
}
