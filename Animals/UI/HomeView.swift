import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var settings: PlaybackSettings
    @State private var filter: Category?
    @State private var selected: Animal?
    @State private var showingSettings = false
    /// The tile that just started playing in no-card mode; it bounces so the child sees
    /// which animal is talking.
    @State private var bouncing: Animal?
    @Namespace private var zoom

    private var visible: [Animal] {
        guard let filter else { return model.animals }
        return model.animals.filter { $0.category == filter }
    }

    var body: some View {
        content
        .sheet(isPresented: $showingSettings) {
            SettingsView(animals: model.animals, credits: model.credits).environmentObject(settings)
        }
    }

    private var content: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 76, maximum: 96), spacing: 12)], spacing: 12) {
                        ForEach(visible) { animal in
                            AnimalTile(
                                animal: animal, isHidden: selected == animal, isBouncing: bouncing == animal,
                                namespace: zoom
                            ) {
                                tap(animal)
                            }
                        }
                    }
                    .padding(.horizontal, 28)
                    .padding(.vertical, 20)
                }
            }

            // The wrapper stays in the tree so hit testing turns off the moment the card
            // starts closing: otherwise the fading card swallows the child's next tap.
            ZStack {
                if let selected {
                    AnimalDetailView(animal: selected, credit: model.photoCredit(for: selected), namespace: zoom, onReplay: { model.play(selected) }, onClose: close)
                }
            }
            .allowsHitTesting(selected != nil)
            .zIndex(1)
        }
    }

    // Two rows on every iPad: seven groups and the shown switches don't share one row
    // even on a 13-inch screen.
    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            CategoryFilter(selection: $filter)
            HStack {
                // Scrolls only when a parent shows more languages than fit beside the
                // gear; the default three never do.
                ScrollView(.horizontal, showsIndicators: false) {
                    QuickStepToggles()
                }
                settingsButton
            }
        }
        .padding(.horizontal, 28)
        .padding(.top, 16)
        .padding(.bottom, 4)
    }

    private var settingsButton: some View {
        Button {
            showingSettings = true
        } label: {
            Image(systemName: "gearshape.fill")
                .font(.system(size: 24, weight: .semibold))
                .foregroundColor(Theme.inkSoft)
                .frame(width: 52, height: 52)
                .background(Circle().fill(Color.white))
        }
        .buttonStyle(SquishButtonStyle())
        .accessibilityLabel("設定")
    }

    private func tap(_ animal: Animal) {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        model.play(animal)
        guard settings.opensCard else {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.5)) { bouncing = animal }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                if bouncing == animal {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { bouncing = nil }
                }
            }
            return
        }
        withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) { selected = animal }
    }

    private func close() {
        model.stop()
        withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) { selected = nil }
    }
}

private struct AnimalTile: View {
    let animal: Animal
    let isHidden: Bool
    let isBouncing: Bool
    let namespace: Namespace.ID
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            // Picture only: the grid is for children who can't read yet; the name is
            // on the card and in the voice.
            AnimalIcon(animal: animal)
                .matchedGeometryEffect(id: animal.id, in: namespace, isSource: !isHidden)
                .padding(12)
                .frame(maxWidth: .infinity)
                .aspectRatio(1, contentMode: .fit)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Theme.tint(animal.category))
                )
                .scaleEffect(isBouncing ? 1.18 : 1)
                .zIndex(isBouncing ? 1 : 0)
                .opacity(isHidden ? 0 : 1)
        }
        .buttonStyle(SquishButtonStyle())
        .accessibilityLabel("\(animal.zh) \(animal.en)")
        .accessibilityIdentifier("tile-\(animal.id)")
    }
}

private struct CategoryFilter: View {
    @Binding var selection: Category?

    var body: some View {
        // Sized to fit a portrait iPad mini (688pt between the margins) with "全部"
        // as a picture only; the scroll view is the fallback for larger text.
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                pill(title: nil, value: nil) {
                    Image(systemName: "square.grid.2x2.fill").font(.system(size: 20, weight: .bold))
                }
                .accessibilityLabel("全部")
                ForEach(Category.allCases) { category in
                    pill(title: category.title, value: category) {
                        IconImage(fileName: category.iconFileName).frame(width: 28, height: 28)
                    }
                }
            }
        }
    }

    private func pill<Icon: View>(title: String?, value: Category?, @ViewBuilder icon: () -> Icon) -> some View {
        let isOn = selection == value
        return Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { selection = value }
        } label: {
            HStack(spacing: 5) {
                icon()
                if let title { Text(title) }
            }
            .font(.system(size: 18, weight: .bold, design: .rounded))
            .foregroundColor(isOn ? .white : Theme.accent(value))
            .padding(.leading, title == nil ? 14 : 8)
            .padding(.trailing, 14)
            .frame(height: 52)
            .background(Capsule().fill(isOn ? Theme.accent(value) : Color.white))
        }
        .buttonStyle(SquishButtonStyle())
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// The switches of the steps shown in Settings, in the playback order, so a parent can
/// change what plays without leaving the grid.
private struct QuickStepToggles: View {
    @EnvironmentObject private var settings: PlaybackSettings

    var body: some View {
        HStack(spacing: 8) {
            ForEach(settings.shownSteps) { setting in
                Button {
                    settings.toggle(setting.step)
                } label: {
                    HStack(spacing: 6) {
                        IconImage(fileName: setting.step.iconFileName).frame(width: 26, height: 26)
                        Text(setting.step.shortLabel)
                    }
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundColor(setting.enabled ? .white : Theme.inkSoft)
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .background(
                        Capsule().fill(setting.enabled ? Theme.ink.opacity(0.85) : Color.white)
                    )
                }
                .buttonStyle(SquishButtonStyle())
                .accessibilityLabel(setting.step.label)
                .accessibilityValue(setting.enabled ? "開" : "關")
            }
        }
    }
}
