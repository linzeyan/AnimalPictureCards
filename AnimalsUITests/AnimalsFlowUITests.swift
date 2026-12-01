import XCTest

/// The child's journey on the real UI, in both orientations: grid, filter, open an
/// animal, close it, open the next; then the parent's settings. Screenshots are kept
/// for human review (make test-ui exports them to build/ui-shots).
@MainActor
final class AnimalsFlowUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
    }

    private func launch(_ orientation: UIDeviceOrientation) {
        XCUIDevice.shared.orientation = orientation
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()
    }

    private func snap(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func flow(prefix: String) {
        let dog = app.buttons["tile-dog"]
        XCTAssertTrue(dog.waitForExistence(timeout: 10))
        snap("\(prefix)-01-home")

        // Every header control must be on screen: a portrait iPad mini once had no room.
        for label in ["全部", "陸地", "海洋", "天空", "動物叫聲", "中文", "英文", "設定"] {
            XCTAssertTrue(app.buttons[label].isHittable, "\(label) is off screen")
        }

        app.buttons["海洋"].tap()
        XCTAssertTrue(app.buttons["tile-whale"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["tile-dog"].exists, "the sea filter still shows land animals")
        snap("\(prefix)-02-sea")

        app.buttons["tile-octopus"].tap()
        let close = app.buttons["detail-close"]
        XCTAssertTrue(close.waitForExistence(timeout: 3))
        sleep(1)
        snap("\(prefix)-03-detail-octopus")
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 3))

        app.buttons["天空"].tap()
        app.buttons["tile-owl"].tap()
        XCTAssertTrue(close.waitForExistence(timeout: 3))
        sleep(1)
        snap("\(prefix)-04-detail-owl")
        // No waiting for the card to fade: a child taps on at once. In landscape the
        // card covers the filter pills and the gear, and once swallowed these taps.
        close.tap()

        // A three-character name, for the widest zhuyin layout; koala is on screen
        // without scrolling in both orientations.
        app.buttons["全部"].tap()
        XCTAssertTrue(app.buttons["tile-koala"].waitForExistence(timeout: 3))
        app.buttons["tile-koala"].tap()
        XCTAssertTrue(close.waitForExistence(timeout: 3))
        sleep(1)
        snap("\(prefix)-05-detail-koala")
        close.tap()
    }

    func testLandscapeFlowAndSettings() {
        launch(.landscapeLeft)
        flow(prefix: "landscape")

        app.buttons["設定"].tap()
        XCTAssertTrue(app.navigationBars["設定"].waitForExistence(timeout: 3))
        snap("landscape-06-settings")
        app.buttons["完成"].tap()
    }

    /// With the card turned off, a tap only plays: the grid stays, nothing covers it.
    func testNoCardMode() {
        launch(.landscapeLeft)
        XCTAssertTrue(app.buttons["tile-dog"].waitForExistence(timeout: 10))
        app.buttons["設定"].tap()
        let toggle = app.switches["opens-card"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 3))
        toggle.switches.firstMatch.tap()
        snap("nocard-01-settings")
        app.buttons["完成"].tap()
        XCTAssertTrue(app.navigationBars["設定"].waitForNonExistence(timeout: 3))

        app.buttons["tile-cat"].tap()
        XCTAssertFalse(app.buttons["detail-close"].waitForExistence(timeout: 1.5), "the card opened anyway")
        snap("nocard-02-grid-after-tap")
        app.buttons["tile-dog"].tap()
        XCTAssertFalse(app.buttons["detail-close"].exists)
    }

    func testCreditsPage() {
        launch(.landscapeLeft)
        XCTAssertTrue(app.buttons["tile-dog"].waitForExistence(timeout: 10))
        app.buttons["設定"].tap()
        app.buttons["credits"].tap()
        XCTAssertTrue(app.navigationBars["照片與聲音來源"].waitForExistence(timeout: 3))
        snap("credits")
    }

    func testPortraitFlow() {
        launch(.portrait)
        flow(prefix: "portrait")
    }
}
