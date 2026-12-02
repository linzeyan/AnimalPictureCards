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
        for label in ["全部", "農場", "野生", "海洋", "鳥類", "蟲蟲", "爬蟲兩棲", "動物叫聲", "中文", "English", "設定"] {
            XCTAssertTrue(app.buttons[label].isHittable, "\(label) is off screen")
        }
        // The other languages stay off the home screen until a parent shows them.
        XCTAssertFalse(app.buttons["日本語"].exists)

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

        app.buttons["鳥類"].tap()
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

        // A parent shows French: it gets a switch on the home screen, already on.
        app.buttons["show-french"].tap()
        XCTAssertEqual(app.switches["step-french"].value as? String, "1")
        snap("landscape-07-settings-french-shown")
        app.buttons["完成"].tap()
        XCTAssertTrue(app.navigationBars["設定"].waitForNonExistence(timeout: 3))
        let french = app.buttons["Français"]
        XCTAssertTrue(french.waitForExistence(timeout: 3))
        XCTAssertTrue(french.isHittable, "Français is off screen")
        XCTAssertEqual(french.value as? String, "開")
        snap("landscape-08-home-french")
    }

    /// With the card turned off, a tap only plays: the grid stays, nothing covers it.
    func testNoCardMode() {
        launch(.landscapeLeft)
        XCTAssertTrue(app.buttons["tile-dog"].waitForExistence(timeout: 10))
        app.buttons["設定"].tap()
        let toggle = app.switches["opens-card"]
        scrollSettings(to: toggle)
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
        let credits = app.buttons["credits"]
        scrollSettings(to: credits)
        credits.tap()
        XCTAssertTrue(app.navigationBars["照片與聲音來源"].waitForExistence(timeout: 3))
        snap("credits")
    }

    /// Eight language rows push the later sections below a landscape sheet's fold,
    /// and a list only builds the rows on screen.
    private func scrollSettings(to element: XCUIElement) {
        XCTAssertTrue(app.navigationBars["設定"].waitForExistence(timeout: 3))
        for _ in 0..<4 where !(element.exists && element.isHittable) {
            app.swipeUp()
        }
        XCTAssertTrue(element.isHittable, "\(element) not reachable in Settings")
    }

    func testPortraitFlow() {
        launch(.portrait)
        flow(prefix: "portrait")
    }

    /// Reported on 1.0.0: 「螢幕轉向時彈出的圖會被截斷，沒有變成橫式」. A child turns the
    /// iPad with a card open; the card must re-lay itself out for the new shape
    /// (photo beside the names in landscape, above them in portrait), not stay cut off
    /// in the old one.
    func test_regression_fb20261202a_cardFollowsRotation() {
        for start in [UIDeviceOrientation.portrait, .landscapeLeft] {
            launch(start)
            // A wide photo: filling a landscape card's narrow picture slot once made
            // the card wider than the screen.
            app.buttons["野生"].tap()
            app.buttons["tile-lion"].tap()
            let close = app.buttons["detail-close"]
            XCTAssertTrue(close.waitForExistence(timeout: 3))
            let turns: [UIDeviceOrientation] = start == .portrait
                ? [.landscapeLeft, .portrait, .landscapeRight]
                : [.portrait, .landscapeLeft, .portraitUpsideDown]
            for orientation in turns {
                XCUIDevice.shared.orientation = orientation
                sleep(2)
                let name = "rotate-\(start.isPortrait ? "p" : "l")-to-\(orientation.rawValue)"
                snap(name)
                assertCardFits(landscape: orientation.isLandscape, name)
            }
            app.terminate()
        }
    }

    private func assertCardFits(landscape: Bool, _ name: String) {
        let window = app.windows.firstMatch.frame
        let close = app.buttons["detail-close"].frame
        let replay = app.buttons["detail-replay"].frame
        let english = app.staticTexts["Lion"].frame
        for (what, frame) in [("close button", close), ("replay button", replay), ("English name", english)] {
            XCTAssertTrue(window.contains(frame), "\(name): \(what) cut off \(frame) in \(window)")
        }
        if landscape {
            XCTAssertGreaterThan(replay.minX, window.midX, "\(name): names not beside the photo in landscape")
        } else {
            XCTAssertGreaterThan(replay.minY, window.midY, "\(name): names not below the photo in portrait")
        }
    }
}
