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

    func testEveryHabitatHasAnimals() {
        for habitat in Habitat.allCases {
            XCTAssertGreaterThanOrEqual(animals.filter { $0.habitat == habitat }.count, 12, "\(habitat)")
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
