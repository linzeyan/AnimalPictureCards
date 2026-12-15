import XCTest
@testable import Animals

final class DetailLayoutTests: XCTestCase {
    /// Portrait sizes in points of the smallest and largest iPads the app runs on.
    private let screens: [(String, CGSize)] = [
        ("iPad mini 4", CGSize(width: 768, height: 1024)),
        ("iPad mini (A17 Pro)", CGSize(width: 744, height: 1133)),
        ("iPad Pro 13-inch", CGSize(width: 1032, height: 1376)),
    ]

    private var orientations: [(String, CGSize)] {
        screens.flatMap { name, size in
            [("\(name) portrait", size), ("\(name) landscape", CGSize(width: size.height, height: size.width))]
        }
    }

    /// Reported on 1.2.0: 「方向有變圖跟著變小，鸚鵡這類的比較旁邊就會很明顯，獅子有部份就
    /// 不見了」. The photo filled a slot of a different shape, so turning the iPad cut the
    /// parrot's head and the lion's paws off. A child must always see the whole animal:
    /// the slot has the photo's own shape, in every orientation and on every iPad.
    func test_regression_fb20261213a_wholePhotoShowsInEveryOrientation() throws {
        for animal in Catalog.load() {
            let aspect = try XCTUnwrap(Catalog.photoAspect(for: animal), "\(animal.id): no photo")
            for (screenName, screen) in orientations {
                let layout = DetailLayout(screen: screen, photoAspect: aspect)
                let slot = layout.picture.width / layout.picture.height
                XCTAssertEqual(slot, aspect, accuracy: 0.01,
                               "\(animal.id) on \(screenName): photo \(aspect) cropped into a \(slot) slot")
            }
        }
    }

    /// Showing the whole photo must not squeeze the names: a 4-character name still
    /// needs room beside or below it, and the card stays on screen.
    func testPhotoLeavesRoomForTheNamesAndFitsTheScreen() {
        for aspect: CGFloat in [2.0 / 3.0, 1, 1.5, 2] {
            for (screenName, screen) in orientations {
                let layout = DetailLayout(screen: screen, photoAspect: aspect)
                let label = "aspect \(aspect) on \(screenName)"
                XCTAssertLessThanOrEqual(layout.card.width, screen.width, label)
                XCTAssertLessThanOrEqual(layout.card.height, screen.height, label)
                XCTAssertGreaterThanOrEqual(layout.namesWidth, 320, label)
                let inner = CGSize(width: layout.card.width - 2 * DetailLayout.padding,
                                   height: layout.card.height - 2 * DetailLayout.padding)
                if layout.wide {
                    XCTAssertLessThanOrEqual(layout.picture.width + DetailLayout.wideGap + layout.namesWidth, inner.width + 0.5, label)
                    XCTAssertLessThanOrEqual(layout.picture.height, inner.height + 0.5, label)
                } else {
                    XCTAssertLessThanOrEqual(layout.picture.width, inner.width + 0.5, label)
                    XCTAssertGreaterThanOrEqual(inner.height - layout.picture.height - DetailLayout.tallGap,
                                                DetailLayout.namesMinHeight - 0.5, label)
                }
            }
        }
    }
}
