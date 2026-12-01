import Foundation

/// One syllable split the way it is typeset: the neutral-tone dot sits above the
/// symbols, the other tone marks sit beside them, first tone has no mark.
struct ZhuyinSyllable: Equatable, Sendable {
    enum Tone: Equatable, Sendable {
        case first, second, third, fourth, neutral

        var mark: String? {
            switch self {
            case .first: nil
            case .second: "ˊ"
            case .third: "ˇ"
            case .fourth: "ˋ"
            case .neutral: "˙"
            }
        }
    }

    let symbols: [String]
    let tone: Tone

    static let initialsAndFinals: Set<Character> = Set(
        "ㄅㄆㄇㄈㄉㄊㄋㄌㄍㄎㄏㄐㄑㄒㄓㄔㄕㄖㄗㄘㄙㄧㄨㄩㄚㄛㄜㄝㄞㄟㄠㄡㄢㄣㄤㄥㄦ"
    )

    init(symbols: [String], tone: Tone) {
        self.symbols = symbols
        self.tone = tone
    }

    /// nil when the text is not a well-formed syllable, so CatalogTests can catch typos
    /// (a stray pinyin letter, a tone mark in the wrong place) in animals.json.
    init?(_ text: String) {
        var body = Substring(text)
        var tone = Tone.first
        if body.first == "˙" {
            tone = .neutral
            body = body.dropFirst()
        } else if let last = body.last {
            switch last {
            case "ˊ": tone = .second
            case "ˇ": tone = .third
            case "ˋ": tone = .fourth
            default: break
            }
            if tone != .first { body = body.dropLast() }
        }
        guard (1...3).contains(body.count), body.allSatisfy(Self.initialsAndFinals.contains) else {
            return nil
        }
        symbols = body.map(String.init)
        self.tone = tone
    }
}
