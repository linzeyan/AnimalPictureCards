import XCTest

/// App Store screenshots, not a test: `make screenshots` runs it on the 13-inch iPad
/// simulator in landscape. One card per habitat, the full board, and the parent's
/// settings, in the order the store page shows them.
@MainActor
final class StoreScreenshots: XCTestCase {
    private var app: XCUIApplication!

    func testStoreScreenshots() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .landscapeLeft
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()
        XCTAssertTrue(app.buttons["tile-lion"].waitForExistence(timeout: 10))

        card("lion", filter: "陸地", name: "store-01-lion")
        app.buttons["全部"].tap()
        snap("store-02-home")
        card("dolphin", filter: "海洋", name: "store-03-dolphin")
        card("parrot", filter: "天空", name: "store-04-parrot")

        app.buttons["全部"].tap()
        app.buttons["設定"].tap()
        XCTAssertTrue(app.navigationBars["設定"].waitForExistence(timeout: 3))
        snap("store-05-settings")
    }

    private func card(_ id: String, filter: String, name: String) {
        app.buttons[filter].tap()
        let tile = app.buttons["tile-\(id)"]
        XCTAssertTrue(tile.waitForExistence(timeout: 3), id)
        tile.tap()
        let close = app.buttons["detail-close"]
        XCTAssertTrue(close.waitForExistence(timeout: 3), id)
        snap(name)
        // The card once grew past the 13-inch screen (the photo's fill size leaked into
        // layout), pushing the close button off screen; the mini never showed it.
        XCTAssertTrue(app.windows.firstMatch.frame.contains(close.frame), "\(id): close button off screen")
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 3), id)
    }

    private func snap(_ name: String) {
        // Long enough for the zoom to settle, the photo to decode and the home
        // indicator to fade.
        Thread.sleep(forTimeInterval: 3)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
