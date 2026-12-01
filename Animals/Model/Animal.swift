import Foundation

enum Habitat: String, Codable, CaseIterable, Identifiable, Sendable {
    case land, sea, air

    var id: String { rawValue }
}

struct Animal: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let habitat: Habitat
    /// Chinese name; one zhuyin syllable per character.
    let zh: String
    let zhuyin: [String]
    let en: String
    /// Only used to derive the icon file name; the app never draws system emoji.
    let emoji: String

    /// Same rule as tools/fetch_icons.py: code points in hex, VS16 dropped, joined by "-".
    var iconFileName: String {
        emoji.unicodeScalars
            .filter { $0.value != 0xFE0F }
            .map { String($0.value, radix: 16) }
            .joined(separator: "-") + ".png"
    }

    /// Pairs each character with its syllable for the ruby layout.
    var zhuyinPairs: [(character: String, syllable: String)] {
        zip(zh.map(String.init), zhuyin).map { ($0, $1) }
    }
}

enum Catalog {
    static func load(from bundle: Bundle = .main) -> [Animal] {
        guard let url = bundle.url(forResource: "animals", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let animals = try? JSONDecoder().decode([Animal].self, from: data)
        else {
            // The catalog ships inside the app; a broken one is a build error, and
            // CatalogTests fails on it before anything ships.
            fatalError("animals.json missing or malformed")
        }
        return animals
    }

    static func iconURL(for animal: Animal, in bundle: Bundle = .main) -> URL? {
        bundle.resourceURL?.appendingPathComponent("Icons/\(animal.iconFileName)")
    }

    static func photoURL(for animal: Animal, in bundle: Bundle = .main) -> URL? {
        bundle.url(forResource: animal.id, withExtension: "jpg", subdirectory: "Photos")
    }

    static func soundURL(for animal: Animal, in bundle: Bundle = .main) -> URL? {
        bundle.url(forResource: animal.id, withExtension: "m4a", subdirectory: "Sounds")
    }

    /// Written by tools/media.py fetch next to the files it describes.
    static func credits(from bundle: Bundle = .main) -> [Credit] {
        guard let url = bundle.url(forResource: "credits", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let credits = try? JSONDecoder().decode([Credit].self, from: data)
        else { fatalError("credits.json missing or malformed") }
        return credits
    }
}

/// Who made a photo or a sound and under which licence; shown on the card and in
/// Settings, as CC BY and CC BY-SA require.
struct Credit: Codable, Hashable, Sendable {
    enum Kind: String, Codable, Sendable { case photo, sound }

    let id: String
    let kind: Kind
    let title: String
    let author: String
    let license: String
    let licenseUrl: String
    let source: String
}
