import XCTest
@testable import Animals

/// animals.json is hand-edited content; these checks stand in for a reviewer so a typo
/// never reaches a child as a wrong reading or a blank tile.
final class CatalogTests: XCTestCase {
    private let animals = Catalog.load()

    func testIdsAreUnique() {
        let ids = animals.map(\.id)
        XCTAssertEqual(ids.count, Set(ids).count, "duplicate ids: \(ids.duplicates)")
    }

    /// An empty group would be a filter button that shows a blank grid.
    func testEveryCategoryHasAnimals() {
        for category in Category.allCases {
            XCTAssertGreaterThanOrEqual(animals.filter { $0.category == category }.count, 4, "\(category)")
        }
    }

    /// The filter and playback buttons are pictures for children who can't read; a
    /// missing file leaves a button with only a word on it.
    func testEveryButtonPictureShips() throws {
        let names = Category.allCases.map(\.iconFileName) + PlaybackStep.allCases.map(\.iconFileName)
        for name in names {
            let url = try XCTUnwrap(Catalog.iconURL(named: name))
            XCTAssertNotNil(UIImage(contentsOfFile: url.path), "missing Icons/\(name)")
        }
    }

    /// The ruby layout pairs characters with syllables one to one; a missing syllable
    /// would shift every reading after it onto the wrong character.
    func testOneZhuyinSyllablePerCharacter() {
        for animal in animals {
            XCTAssertEqual(animal.zh.count, animal.zhuyin.count, "\(animal.id): \(animal.zh) \(animal.zhuyin)")
        }
    }

    func testEveryZhuyinSyllableIsWellFormed() {
        for animal in animals {
            for syllable in animal.zhuyin {
                XCTAssertNotNil(ZhuyinSyllable(syllable), "\(animal.id): \(syllable)")
            }
        }
    }

    /// Japanese is written in kana: the synthesizer can misread kanji (鹿 as か or
    /// しか), and a child hears the wrong word with no text to correct it.
    func testJapaneseAndPortugueseNamesAreSpeakable() throws {
        let kana = try NSRegularExpression(pattern: "^[\\p{Hiragana}\\p{Katakana}ー]+$")
        for animal in animals {
            let range = NSRange(animal.ja.startIndex..., in: animal.ja)
            XCTAssertNotNil(kana.firstMatch(in: animal.ja, range: range), "\(animal.id): \(animal.ja)")
            XCTAssertFalse(animal.pt.trimmingCharacters(in: .whitespaces).isEmpty, "\(animal.id): no Portuguese name")
        }
    }

    func testEveryIconShipsWithItsLicense() throws {
        for animal in animals {
            let url = try XCTUnwrap(Catalog.iconURL(for: animal))
            XCTAssertNotNil(UIImage(contentsOfFile: url.path), "\(animal.id): missing \(url.lastPathComponent)")
        }
        let license = try XCTUnwrap(Bundle.main.resourceURL?.appendingPathComponent("Icons/LICENSE"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: license.path), "Noto's OFL must ship beside the icons")
    }
}

final class ZhuyinSyllableTests: XCTestCase {
    func testTonesAreSplitFromSymbols() {
        XCTAssertEqual(ZhuyinSyllable("ㄍㄡˇ"), ZhuyinSyllable(symbols: ["ㄍ", "ㄡ"], tone: .third))
        XCTAssertEqual(ZhuyinSyllable("ㄇㄠ"), ZhuyinSyllable(symbols: ["ㄇ", "ㄠ"], tone: .first))
        XCTAssertEqual(ZhuyinSyllable("˙ㄗ"), ZhuyinSyllable(symbols: ["ㄗ"], tone: .neutral))
        XCTAssertEqual(ZhuyinSyllable("ㄒㄩㄥˊ"), ZhuyinSyllable(symbols: ["ㄒ", "ㄩ", "ㄥ"], tone: .second))
    }

    func testMalformedSyllablesAreRejected() {
        XCTAssertNil(ZhuyinSyllable(""))
        XCTAssertNil(ZhuyinSyllable("gou3"), "pinyin slipped in")
        XCTAssertNil(ZhuyinSyllable("ㄗ˙"), "neutral dot belongs in front")
        XCTAssertNil(ZhuyinSyllable("ˇㄍㄡ"), "tone mark belongs at the end")
        XCTAssertNil(ZhuyinSyllable("ㄍㄡˇˇ"))
    }
}

private extension Array where Element: Hashable {
    var duplicates: [Element] {
        var seen = Set<Element>()
        return filter { !seen.insert($0).inserted }
    }
}
