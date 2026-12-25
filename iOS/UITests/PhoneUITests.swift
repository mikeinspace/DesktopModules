import XCTest

/// Walks through the app with sample settings and keeps a picture of every card.
final class PhoneUITests: XCTestCase {
    private static let names = [
        "Weather", "Kitchen Timer", "BTC Price", "Pocket Radio", "Boiled Sweets", "QR Maker", "World Clock", "News",
        "mempool.space", "Sound Mixer", "Beat Box", "Moon Dial", "Blockfall", "Minefield", "Pocket Golf", "Calculator",
        "Unit Converter", "Notepad", "Game of Life", "Dice Tray", "Glimmer Bay", "The Honey Road", "Paint Chips", "Rubber Stamps"
    ]

    override func setUp() { continueAfterFailure = true }

    private func launch(cards: [String]? = nil, theme: String = "Default") -> XCUIApplication {
        let app = XCUIApplication()
        let place = #"{"id":6167865,"name":"Toronto","admin1":"Ontario","country":"Canada","latitude":43.70011,"longitude":-79.4163}"#
        app.launchArguments = [
            "-IslandTheme", theme, "-PhoneSkipsAlerts", "YES", "-QRMakerLink", "https://example.com",
            "-IslandWeatherPlace", "<" + Data(place.utf8).map { String(format: "%02x", $0) }.joined() + ">"
        ]
        if let cards { app.launchArguments += ["-PhoneCards", "(" + cards.map { "\"\($0)\"" }.joined(separator: ",") + ")"] }
        app.launch()
        return app
    }

    private func keep(_ name: String) {
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }

    private func header(_ card: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["header." + card].firstMatch
    }

    func testEveryCard() {
        let app = launch(cards: Self.names)
        XCTAssertTrue(header("Weather", in: app).waitForExistence(timeout: 20))
        sleep(6)
        for page in 0..<(Self.names.count / 3) {
            if page > 0 { app.buttons["Page \(page + 1) of \(Self.names.count / 3)"].tap(); sleep(3) }
            for card in Self.names[page * 3..<page * 3 + 3] {
                XCTAssertTrue(header(card, in: app).isHittable, card)
            }
            keep("page-\(page + 1)")
        }
        // The live cards have had time to load by now.
        app.buttons["Page 1 of \(Self.names.count / 3)"].tap()
        sleep(15)
        keep("live-1")
        app.buttons["Page 3 of \(Self.names.count / 3)"].tap()
        sleep(5)
        keep("live-3")
    }

    func testThemes() {
        let shown = ["Weather", "Calculator", "World Clock", "Notepad", "News", "BTC Price"]
        for theme in ["Vaporwave", "Deep Ocean", "Walnut", "Gold Leaf", "Petri Dish", "Riso", "Departures", "Aqua", "Classic", "Workbench", "Pocket"] {
            let app = launch(cards: shown, theme: theme)
            XCTAssertTrue(header("Weather", in: app).waitForExistence(timeout: 20))
            sleep(3)
            keep("theme-" + theme)
        }
    }

    /// A swipe turns the page, except where it winds a dial or moves something in a game.
    func testSwipes() {
        let app = launch(cards: ["Kitchen Timer", "Boiled Sweets", "World Clock", "News"])
        XCTAssertTrue(header("Kitchen Timer", in: app).waitForExistence(timeout: 20))
        let dial = app.descendants(matching: .any)["Timer dial"].firstMatch
        XCTAssertTrue(dial.exists)
        XCTAssertEqual(dial.value as? String, "10:00")
        // Right to left under the middle is clockwise, which winds it up.
        dial.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.65))
            .press(forDuration: 0.05, thenDragTo: dial.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.65)))
        XCTAssertTrue(header("Kitchen Timer", in: app).isHittable, "Winding the dial turned the page")
        XCTAssertNotEqual(dial.value as? String, "10:00")
        XCTAssertTrue(app.buttons["Stop"].firstMatch.exists, "Letting go should start the timer")
        keep("timer-running")
        app.buttons["Stop"].firstMatch.tap()

        let sweets = app.descendants(matching: .any)["card.Boiled Sweets"].firstMatch
        sweets.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.5))
            .press(forDuration: 0.05, thenDragTo: sweets.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)))
        XCTAssertTrue(header("Kitchen Timer", in: app).isHittable, "A move in a game turned the page")

        // Each of these places has its own way of taking touches: a title and plain artwork.
        let title = header("World Clock", in: app)
        for (name, x, y) in [("title", 0.85, 0.5), ("artwork", 0.85, 3.0)] {
            title.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y))
                .press(forDuration: 0.01, thenDragTo: title.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: y)))
            sleep(2)
            XCTAssertTrue(header("News", in: app).isHittable, "A swipe on a card's \(name) should turn the page")
            keep("swiped-\(name)")
            app.buttons["Page 1 of 2"].tap()
            sleep(2)
        }
        title.swipeLeft()
        sleep(2)
        XCTAssertTrue(header("News", in: app).isHittable, "A flick on a title should turn the page")
        keep("swiped")
    }

    func testSheets() {
        let app = launch(cards: ["World Clock", "QR Maker", "Notepad", "Calculator"])
        XCTAssertTrue(header("World Clock", in: app).waitForExistence(timeout: 20))
        app.buttons["Themes"].tap()
        XCTAssertTrue(app.buttons["Walnut"].waitForExistence(timeout: 20))
        sleep(1)
        keep("sheet-themes")
        app.buttons["Done"].firstMatch.tap()

        app.buttons["Add or arrange cards"].tap()
        XCTAssertTrue(app.buttons["Add Weather"].waitForExistence(timeout: 5))
        sleep(1)
        keep("sheet-cards")
        app.buttons["Add Weather"].tap()
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(header("Weather", in: app).waitForExistence(timeout: 5))
        app.buttons["Page 1 of 2"].tap()
        sleep(1)

        header("World Clock", in: app).tap()
        XCTAssertTrue(app.buttons["Move Down"].waitForExistence(timeout: 5))
        sleep(1)
        keep("sheet-options")
        app.buttons["Move Down"].tap()
        sleep(1)
        XCTAssertLessThan(header("QR Maker", in: app).frame.minY, header("World Clock", in: app).frame.minY)

        app.buttons["Note"].firstMatch.tap()
        app.buttons["Add a note"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Make Code"].waitForExistence(timeout: 5))
        app.typeText("Sample note")
        keep("sheet-form")
        app.buttons["Make Code"].tap()
        XCTAssertTrue(app.buttons["Edit Sample note"].waitForExistence(timeout: 5))
        app.buttons["Share"].firstMatch.tap()
        sleep(3)
        keep("sheet-share")
        app.terminate()
    }

    /// The lowest card has to rise above the keyboard while it is being typed in.
    func testTypingStaysInView() {
        let app = launch(cards: ["World Clock", "Moon Dial", "Notepad"])
        XCTAssertTrue(header("Notepad", in: app).waitForExistence(timeout: 20))
        app.buttons["Write a note…"].firstMatch.tap()
        let editor = app.textViews["Notepad"].firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10))
        sleep(1)
        app.typeText("Milk")
        expectation(for: NSPredicate(format: "value CONTAINS 'Milk'"), evaluatedWith: editor)
        waitForExpectations(timeout: 10)
        XCTAssertLessThanOrEqual(editor.frame.maxY, app.keyboards.firstMatch.frame.minY)
        keep("typing")
    }
}
