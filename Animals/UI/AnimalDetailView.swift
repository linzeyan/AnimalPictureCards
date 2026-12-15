import SwiftUI

struct AnimalDetailView: View {
    let animal: Animal
    let credit: Credit?
    let namespace: Namespace.ID
    let onReplay: () -> Void
    let onClose: () -> Void

    var body: some View {
        GeometryReader { proxy in
            let layout = DetailLayout(screen: proxy.size, photoAspect: Catalog.photoAspect(for: animal) ?? 4 / 3)
            ZStack {
                Color.black.opacity(0.28)
                    .ignoresSafeArea()
                    .onTapGesture(perform: onClose)
                    .transition(.opacity)

                card(layout)
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
            }
        }
    }

    private func card(_ layout: DetailLayout) -> some View {
        let stack = layout.wide ? AnyLayoutBox.horizontal : AnyLayoutBox.vertical
        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 44, style: .continuous)
                .fill(Theme.background)
                .shadow(color: .black.opacity(0.18), radius: 30, y: 12)

            stack.stack {
                picture
                    .frame(width: layout.picture.width, height: layout.picture.height)
                names(width: layout.namesWidth)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(DetailLayout.padding)

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 26, weight: .heavy))
                    .foregroundColor(Theme.inkSoft)
                    .frame(width: 64, height: 64)
                    .background(Circle().fill(Color.white))
            }
            .buttonStyle(SquishButtonStyle())
            .padding(20)
            .accessibilityLabel("關閉")
            .accessibilityIdentifier("detail-close")
        }
        .frame(width: layout.card.width, height: layout.card.height)
    }

    /// The real photo fills the frame; the grid icon flies in as a badge on its corner,
    /// so the child sees that the cartoon and the photo are the same animal.
    private var picture: some View {
        ZStack(alignment: .topTrailing) {
            AnimalPhoto(animal: animal)
                .clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 36, style: .continuous).strokeBorder(Color.black.opacity(0.1), lineWidth: 1))
                .overlay(alignment: .bottomLeading) {
                    if let credit {
                        Text("\(credit.author.isEmpty ? "Wikimedia Commons" : credit.author) · \(credit.license)")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.white)
                            .lineLimit(1)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(Color.black.opacity(0.45)))
                            .padding(14)
                            .accessibilityHidden(true)
                    }
                }
            AnimalIcon(animal: animal)
                .matchedGeometryEffect(id: animal.id, in: namespace)
                .padding(14)
                .frame(width: 112, height: 112)
                .background(Circle().fill(Theme.tint(animal.category)))
                .overlay(Circle().stroke(Color.white, lineWidth: 5))
                .shadow(color: .black.opacity(0.15), radius: 8, y: 3)
                .offset(x: 18, y: -18)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onReplay)
    }

    private func names(width: CGFloat) -> some View {
        // Text scaling can't shrink the ruby row (it is many Texts side by side), so
        // the size is worked out from the width: one character with its zhuyin
        // column measures about 1.75 × the font size; 2 leaves a margin.
        let fitted = (width - 24) / (2 * CGFloat(animal.zh.count))
        return VStack(spacing: 28) {
            ZhuyinNameView(animal: animal, size: min(110, fitted))
            Text(animal.en)
                .font(.system(size: 64, weight: .heavy, design: .rounded))
                .foregroundColor(Theme.accent(animal.category))
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            Button(action: onReplay) {
                Label("再聽一次", systemImage: "speaker.wave.2.fill")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 30)
                    .frame(height: 68)
                    .background(Capsule().fill(Theme.accent(animal.category)))
            }
            .buttonStyle(SquishButtonStyle())
            .accessibilityIdentifier("detail-replay")
        }
        .padding(.horizontal, 12)
    }
}

/// HStack or VStack chosen at run time; AnyLayout would do this but needs iOS 16.
private enum AnyLayoutBox {
    case horizontal, vertical

    @ViewBuilder
    func stack<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        switch self {
        case .horizontal: HStack(spacing: DetailLayout.wideGap) { content() }
        case .vertical: VStack(spacing: DetailLayout.tallGap) { content() }
        }
    }
}
