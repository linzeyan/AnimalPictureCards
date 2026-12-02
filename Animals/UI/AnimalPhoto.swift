import SwiftUI
import UIKit

/// The animal's real photo, decoded off the main thread: a 1600 px JPEG takes long
/// enough on an iPad mini 4 to stutter the card's zoom if decoded while it animates.
struct AnimalPhoto: View {
    let animal: Animal
    @State private var image: UIImage?

    var body: some View {
        // The photo sits in an overlay so it takes the size it is given: as a ZStack
        // child, scaledToFill made the stack as wide as the filled photo, and on a
        // 13-inch iPad in landscape that pushed the card past the screen edges.
        Theme.tint(animal.category)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .transition(.opacity)
                }
            }
            .clipped()
        .task(id: animal.id) {
            image = nil
            guard let url = Catalog.photoURL(for: animal) else { return }
            let decoded = await Task.detached(priority: .userInitiated) {
                UIImage(contentsOfFile: url.path)?.preparingForDisplay()
            }.value
            withAnimation(.easeOut(duration: 0.25)) { image = decoded }
        }
        .accessibilityHidden(true)
    }
}
