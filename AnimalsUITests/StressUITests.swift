import XCTest

@MainActor
final class StressUITests: XCTestCase {
    private var app: XCUIApplication!
    private var window: CGRect = .zero
    private var marks: FileHandle?

    override func setUp() async throws {
        continueAfterFailure = false
        if let path = ProcessInfo.processInfo.environment["STRESS_MARKS"] {
            FileManager.default.createFile(atPath: path, contents: nil)
            marks = FileHandle(forWritingAtPath: path)
        }
    }

    func testStressEveryFeature() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()
        XCTAssertTrue(app.buttons["tile-dog"].waitForExistence(timeout: 10))
        window = app.windows.firstMatch.frame

        idle("idle-after-launch", 8)

        phase("scroll-grid") {
            for _ in 0..<3 {
                for _ in 0..<10 { app.swipeUp(velocity: .fast) }
                for _ in 0..<10 { app.swipeDown(velocity: .fast) }
            }
        }

        let pills = try frames(key: \.label) { $0.elementType == .button && Self.pillLabels.contains($0.label) }
        let buttons = try frames(key: \.label) { $0.elementType == .button }.keys.sorted()
        XCTAssertEqual(pills.count, Self.pillLabels.count, "buttons on screen: \(buttons)")
        phase("filter-cycle") {
            for _ in 0..<5 {
                for label in Self.pillLabels { tap(pills[label]) }
            }
            tap(pills["全部"])
        }

        for round in 1...2 {
            try phase("cards-round\(round)") {
                for label in Self.pillLabels.dropFirst() {
                    tap(pills[label])
                    usleep(600_000)
                    for (_, frame) in try tiles().prefix(10) {
                        tap(frame)
                        usleep(1_000_000)
                        closeCard()
                    }
                }
                tap(pills["全部"])
            }
        }

        try phase("replay-spam") {
            tap(try tile("tile-dog"))
            usleep(1_000_000)
            let picture = CGRect(x: window.width * 0.3, y: window.height * 0.5, width: 1, height: 1)
            for _ in 0..<40 { tap(picture) }
            closeCard()
        }

        try phase("rotate-with-card") {
            tap(pills["野生"])
            usleep(600_000)
            tap(try tile("tile-lion"))
            usleep(1_000_000)
            for orientation in [UIDeviceOrientation.portrait, .landscapeLeft, .portrait, .landscapeRight,
                                .portraitUpsideDown, .landscapeLeft] {
                XCUIDevice.shared.orientation = orientation
                usleep(1_000_000)
            }
            window = app.windows.firstMatch.frame
            closeCard()
            tap(pills["全部"])
        }

        let steps = try frames(key: \.label) { $0.elementType == .button && ["動物叫聲", "中文", "English"].contains($0.label) }
        phase("quick-step-toggles") {
            for _ in 0..<10 {
                for label in ["動物叫聲", "中文", "English"] { tap(steps[label]) }
            }
        }

        phase("settings-and-credits") {
            for _ in 0..<3 {
                app.buttons["設定"].tap()
                XCTAssertTrue(app.navigationBars["設定"].waitForExistence(timeout: 3))
                for _ in 0..<4 { app.buttons["show-french"].tap() }
                let credits = app.buttons["credits"]
                for _ in 0..<4 where !(credits.exists && credits.isHittable) { app.swipeUp() }
                credits.tap()
                XCTAssertTrue(app.navigationBars["照片與聲音來源"].waitForExistence(timeout: 5))
                for _ in 0..<15 { app.swipeUp(velocity: .fast) }
                app.navigationBars.buttons.firstMatch.tap()
                app.buttons["完成"].tap()
                XCTAssertTrue(app.navigationBars["設定"].waitForNonExistence(timeout: 3))
            }
        }

        app.buttons["設定"].tap()
        let opensCard = app.switches["opens-card"]
        for _ in 0..<4 where !(opensCard.exists && opensCard.isHittable) { app.swipeUp() }
        opensCard.switches.firstMatch.tap()
        app.buttons["完成"].tap()
        XCTAssertTrue(app.navigationBars["設定"].waitForNonExistence(timeout: 3))
        let grid = try tiles()
        phase("no-card-rapid-taps") {
            for _ in 0..<3 {
                for (_, frame) in grid { tap(frame) }
            }
        }

        idle("idle-end", 15)
    }

    private static let pillLabels = ["全部", "農場", "野生", "海洋", "鳥類", "蟲蟲", "爬蟲兩棲"]

    private func phase(_ name: String, settle: UInt32 = 3, _ body: () throws -> Void) rethrows {
        if let only = ProcessInfo.processInfo.environment["STRESS_ONLY"],
           !only.split(separator: ",").contains(Substring(name)) { return }
        mark(name, "begin")
        try body()
        sleep(settle)
        mark(name, "end")
    }

    private func idle(_ name: String, _ seconds: UInt32) {
        phase(name, settle: seconds) {}
    }

    private func mark(_ name: String, _ edge: String) {
        let line = "\(Date().timeIntervalSince1970)\t\(name)\t\(edge)\n"
        print("STRESS \(line)", terminator: "")
        marks?.write(Data(line.utf8))
    }

    /// Frames from one accessibility snapshot.
    private func frames(key: KeyPath<XCUIElementSnapshot, String> = \.identifier,
                        where match: (XCUIElementSnapshot) -> Bool) throws -> [String: CGRect] {
        var found: [String: CGRect] = [:]
        func walk(_ node: XCUIElementSnapshot) {
            if match(node) { found[node[keyPath: key]] = node.frame }
            node.children.forEach(walk)
        }
        walk(try app.snapshot())
        return found
    }

    /// Tiles wholly on screen below the header, top-left first.
    private func tiles() throws -> [(id: String, frame: CGRect)] {
        try frames(where: { $0.identifier.hasPrefix("tile-") })
            .filter { window.contains($0.value) && $0.value.minY > 150 }
            .map { (id: $0.key, frame: $0.value) }
            .sorted { ($0.frame.minY, $0.frame.minX) < ($1.frame.minY, $1.frame.minX) }
    }

    private func tile(_ id: String) throws -> CGRect? {
        try tiles().first { $0.id == id }?.frame
    }

    private func tap(_ frame: CGRect?, file: StaticString = #filePath, line: UInt = #line) {
        guard let frame else { return XCTFail("nothing to tap", file: file, line: line) }
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: frame.midX, dy: frame.midY))
            .tap()
    }

    /// The dimmed backdrop left of the card closes it, as a child's tap beside the card does.
    private func closeCard() {
        tap(CGRect(x: 12, y: window.height * 0.5, width: 1, height: 1))
        usleep(600_000)
    }
}
