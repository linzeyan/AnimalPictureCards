import SwiftUI
import ImageIO
import UIKit

/// The grid icon from Resources/Icons. Decoded once per animal: the grid re-renders
/// on every filter change and scrolling would otherwise decode the same PNGs again.
struct AnimalIcon: View {
    let animal: Animal

    var body: some View {
        IconImage(fileName: animal.iconFileName)
    }
}

/// Any picture in Resources/Icons by file name: animals, and the flags and animals
/// on the filter and playback buttons.
struct IconImage: View {
    let fileName: String

    var body: some View {
        if let image = IconCache.image(named: fileName) {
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
    private static let maxPixelSize = 192
    private static var images: [String: UIImage] = [:]

    static func image(named fileName: String) -> UIImage? {
        if let cached = images[fileName] { return cached }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceShouldCacheImmediately: true,
        ] as CFDictionary
        guard let url = Catalog.iconURL(named: fileName),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options)
        else { return nil }
        let image = UIImage(cgImage: thumbnail)
        images[fileName] = image
        return image
    }
}
