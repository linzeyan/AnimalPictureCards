import SwiftUI

@main
struct AnimalsApp: App {
    @StateObject private var model = AppModel()

    init() {
        #if DEBUG
        // UI tests start from the parent's defaults every run, whatever a failed run
        // left behind.
        if CommandLine.arguments.contains("-uiTesting"), let domain = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: domain)
        }
        #endif
        SystemStepPlayer.configureAudioSession()
    }

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(model)
                .environmentObject(model.settings)
                .preferredColorScheme(.light)
        }
    }
}

@MainActor
final class AppModel: ObservableObject {
    let animals = Catalog.load()
    let credits = Catalog.credits()
    let settings = PlaybackSettings()
    private let sequencer = PlaybackSequencer(player: SystemStepPlayer())

    func play(_ animal: Animal) {
        sequencer.play(animal, steps: settings.enabledSteps)
    }

    func stop() {
        sequencer.stop()
    }

    func photoCredit(for animal: Animal) -> Credit? {
        credits.first { $0.id == animal.id && $0.kind == .photo }
    }
}
