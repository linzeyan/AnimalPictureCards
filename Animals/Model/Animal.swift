import Foundation
import ImageIO

/// The filter row. Groups a child (and the grown-up naming them) would sort animals
/// into, not taxonomy: a penguin lives with the sea animals, a bat with the wild ones.
enum Category: String, Codable, CaseIterable, Identifiable, Sendable {
    case farm, wild, sea, bird, insect, reptile

    var id: String { rawValue }
}

struct Animal: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let category: Category
    /// Chinese name; one zhuyin syllable per character.
    let zh: String
    let zhuyin: [String]
    let en: String
    /// Spoken only, never shown: written the way a Japanese picture book would
    /// (kana, not kanji), so the synthesizer cannot pick a wrong reading.
    let ja: String
    /// Spoken only, never shown; Brazilian Portuguese.
    let pt: String
    /// Spoken only, never shown: French, Spanish as spoken in Spain, and Korean in
    /// Hangul. Like `pt`, no article, the way a picture book labels a picture.
    let fr: String
    let es: String
    let ko: String
    /// Only used to derive the icon file name; the app never draws system emoji. Nil
    /// for an animal Unicode has no emoji for: its icon is drawn for this app
    /// (tools/icons/<id>.svg, or <id>.png redrawn from its photo).
    let emoji: String?

    /// Same rule as tools/fetch_icons.py: code points in hex, VS16 dropped, joined by
    /// "-"; the animal's id when it has no emoji.
    var iconFileName: String {
        guard let emoji else { return "\(id).png" }
        return emoji.unicodeScalars
            .filter { $0.value != 0xFE0F }
            .map { String($0.value, radix: 16) }
            .joined(separator: "-") + ".png"
    }

    /// Spoken only: a homophone spelling for a name the zh-TW voice misreads. Skunk
    /// is 殠鼬 because 美佳 reads 臭 as ㄒㄧㄡˋ (checked by ear on macOS's 美佳).
    var zhSpeech: String? = nil
    /// What the zh-TW synthesizer is given in place of `zh`.
    var spokenZh: String { zhSpeech ?? zh }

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
        iconURL(named: animal.iconFileName, in: bundle)
    }

    static func iconURL(named fileName: String, in bundle: Bundle = .main) -> URL? {
        bundle.resourceURL?.appendingPathComponent("Icons/\(fileName)")
    }

    static func photoURL(for animal: Animal, in bundle: Bundle = .main) -> URL? {
        bundle.url(forResource: animal.id, withExtension: "jpg", subdirectory: "Photos")
    }

    static func photoAspect(for animal: Animal, in bundle: Bundle = .main) -> CGFloat? {
        guard let url = photoURL(for: animal, in: bundle),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? CGFloat,
              let height = properties[kCGImagePropertyPixelHeight] as? CGFloat, height > 0
        else { return nil }
        return width / height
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
