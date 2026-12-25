import SwiftUI
import XCTest
@testable import DesktopModules

@MainActor
final class CardTests: XCTestCase {
    private var defaults: UserDefaults!
    private let suite = "local.desktopmodules.phone.tests"

    override func setUp() async throws {
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    func testStartersFillPagesOfThree() {
        let order = CardOrder(saved: nil)
        XCTAssertEqual(order.pages.first, [.weather, .kitchenTimer, .bitcoin])
        XCTAssertTrue(order.pages.allSatisfy { $0.count == 3 })
        XCTAssertEqual(Set(order.cards + order.unused), Set(CardOrder.available))
        XCTAssertEqual(Set(CardOrder.available).count, CardOrder.available.count)
    }

    func testSavedOrderSkipsWhatItCannotShow() {
        let order = CardOrder(saved: ["News", "Photo Frame", "News", "Not a Card", "Weather"])
        XCTAssertEqual(order.cards, [.news, .weather])
        XCTAssertEqual(CardOrder(saved: []).pages, [[]])
    }

    func testMoves() {
        var order = CardOrder([.weather, .news, .golf, .life])
        order.shift(.golf, by: -1)
        XCTAssertEqual(order.cards, [.weather, .golf, .news, .life])
        order.shift(.weather, by: 3)
        XCTAssertEqual(order.cards, [.life, .golf, .news, .weather])
        order.shift(.news, by: 3)
        XCTAssertEqual(order.cards, [.life, .golf, .weather, .news])
        order.move(.news, to: .golf)
        XCTAssertEqual(order.cards, [.life, .news, .golf, .weather])
        order.move(.life, to: .golf)
        XCTAssertEqual(order.cards, [.news, .golf, .life, .weather])
        order.add(.golf)
        order.add(.playback)
        XCTAssertEqual(order.cards.count, 4)
        order.remove(.golf)
        XCTAssertEqual(order.page(of: .weather), 0)
    }

    func testStoreRemembersCardsAndTheme() {
        let store = CardStore(defaults: defaults)
        store.page = 4
        for card in store.order.cards.dropFirst(4) { store.order.remove(card) }
        XCTAssertEqual(store.page, 1)
        store.theme = .walnut
        let again = CardStore(defaults: defaults)
        XCTAssertEqual(again.order, store.order)
        XCTAssertEqual(again.theme, .walnut)
        defaults.set("macOS", forKey: IslandTheme.key)
        XCTAssertEqual(CardStore(defaults: defaults).theme, .standard)
    }

    func testTimerDoesNotRingLate() {
        var rings = 0
        let timer = KitchenTimer(defaults: defaults, ring: { rings += 1 }, silence: {})
        let start = Date()
        timer.wind(to: 60)
        timer.start(at: start)
        timer.tick(at: start.addingTimeInterval(61))
        XCTAssertEqual(rings, 1)
        timer.wind(to: 60)
        timer.start(at: start)
        timer.tick(at: start.addingTimeInterval(600))
        XCTAssertEqual(rings, 1)
        XCTAssertTrue(timer.finished)
        timer.stop()
    }

    func testResourcesAreInTheApp() {
        XCTAssertNotNil(KitchenTimer.bell)
        for (theme, name) in ModuleTheme.materials { XCTAssertNotNil(theme.headerTexture, name) }
        XCTAssertNotNil(UIFont(name: "DesktopPixel-Regular", size: 10) ?? PixelFont.appKit(11, bold: false))
        XCTAssertTrue(PixelFont.appKit(11, bold: false).fontName.hasPrefix("DesktopPixel"))
        for theme in CardStore.themes { XCTAssertNotNil(theme.rawValue) }
    }

    func testCodePictureScans() throws {
        let code = try XCTUnwrap(QRCode("https://example.com"))
        let image = try XCTUnwrap(CIImage(image: code.picture()))
        let detector = CIDetector(ofType: CIDetectorTypeQRCode, context: nil, options: nil)
        let found = detector?.features(in: image).first as? CIQRCodeFeature
        XCTAssertEqual(found?.messageString, "https://example.com")
    }

    func testColorsSurviveTheTrip() throws {
        let color = ModuleBackground.Color(hex: 0x3fa7d6).appKitColor
        XCTAssertEqual(PaintRack.value(color), 0x3fa7d6)
        let mixed = try XCTUnwrap(UIColor.black.blended(withFraction: 0.5, of: .white))
        XCTAssertEqual(mixed.redComponent, 0.5, accuracy: 0.01)
    }

    /// The dial has to be known to the pager in the pages' own coordinates, on the second page too.
    func testDragAreasFollowTheirCards() async throws {
        defaults.set(["World Clock", "News", "Notepad", "Kitchen Timer"], forKey: CardStore.cardsKey)
        let store = CardStore(defaults: defaults)
        // A window without a scene never lays out its pages.
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        let width = window.bounds.width
        window.rootViewController = UIHostingController(rootView: PhoneHome(store: store, session: CardSession()))
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        // The app that runs the tests has a page of its own, with nothing square at the top of its second page.
        func found() -> Bool { DragAreas.frames.values.contains { $0.minX > width && $0.minY < 200 && $0.width > 120 && abs($0.width - $0.height) < 1 } }
        for _ in 0..<100 where !found() { try await Task.sleep(for: .milliseconds(100)) }
        XCTAssertTrue(found(), "\(DragAreas.frames.values)")
    }
}
