import SwiftUI
import UIKit

/// The grid icon from Resources/Icons. Decoded once per animal: the grid re-renders
/// on every filter change and scrolling would otherwise decode the same PNGs again.
struct AnimalIcon: View {
    let animal: Animal

    var body: some View {
        if let image = IconCache.image(for: animal) {
            Image(uiImage: image)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
        } else {
            Color.clear
        }
    }
}

@MainActor
private enum IconCache {
    private static var images: [String: UIImage] = [:]

    static func image(for animal: Animal) -> UIImage? {
        if let cached = images[animal.id] { return cached }
        guard let url = Catalog.iconURL(for: animal), let image = UIImage(contentsOfFile: url.path) else {
            return nil
        }
        images[animal.id] = image
        return image
    }
}
