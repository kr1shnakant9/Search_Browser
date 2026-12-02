import AppKit
import SwiftUI
import XCTest
@testable import Search

/// Keep the card in full screen (#1152): off, the page goes edge to edge
/// when the window fills the screen (#607); on, it stays a card there too.
@MainActor
final class CardFullScreenTests: XCTestCase {
    override class func setUp() {
        TestWorld.enter()
        super.setUp()
    }

    func testCardInFullScreenOnlyWhenTurnedOn() {
        _ = NSApplication.shared
        let browser = Browser(record: WindowRecord())
        defer { browser.closeAll() }
        let prefs = browser.prefs
        let saved = (prefs.sidebar, prefs.cards, prefs.cardsInFullScreen)
        defer { prefs.sidebar = saved.0; prefs.cards = saved.1; prefs.cardsInFullScreen = saved.2 }
        prefs.sidebar = true
        prefs.cards = true
        prefs.cardsInFullScreen = false

        browser.fullScreen = false
        XCTAssertTrue(browser.asCards, "A card in a window")
        browser.fullScreen = true
        XCTAssertFalse(browser.asCards, "Off: edge to edge in full screen, as before")

        prefs.cardsInFullScreen = true
        XCTAssertTrue(browser.asCards, "On: still a card in full screen")
        prefs.cards = false
        XCTAssertFalse(browser.asCards, "Edge to edge chosen: never a card")
        prefs.cards = true
        prefs.sidebar = false
        XCTAssertFalse(browser.asCards, "Tabs across the top: never a card")
    }

    func testOffByDefault() {
        let store = UserDefaults(suiteName: "card-fullscreen-\(UUID().uuidString)")!
        XCTAssertFalse(store.bool(forKey: "layout.cardsFullScreen"))
        XCTAssertNotNil(SettingsIndex.items.first { $0.id == "layout.cardsFullScreen" })
    }

    func testEdgeToEdgePageRoundsOnlyWhenItsWindowFillsTheScreen() async throws {
        _ = NSApplication.shared
        let browser = Browser(record: WindowRecord())
        let prefs = browser.prefs
        let saved = (prefs.sidebar, prefs.cards, prefs.splitView)
        prefs.sidebar = true
        prefs.cards = false
        prefs.splitView = false
        defer {
            browser.closeAll()
            (prefs.sidebar, prefs.cards, prefs.splitView) = saved
        }
        browser.welcoming = false
        browser.newsShowing = false
        browser.newTab()
        let tab = try XCTUnwrap(browser.active)
        tab.go(to: try XCTUnwrap(URL(string: "about:blank")))

        let window = NSWindow(contentRect: NSRect(x: -20_000, y: -20_000, width: 900, height: 600),
                              styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        browser.window = window
        window.contentView = NSHostingView(rootView: ContentView(browser: browser))
        window.orderFrontRegardless()
        defer {
            ContentView.forget(browser)
            window.contentView = nil
            window.close()
        }

        try await Task.sleep(for: .milliseconds(400))
        let stage = try XCTUnwrap(tab.web.superview as? StageView)
        let layer = try XCTUnwrap(stage.layer)
        XCTAssertEqual(layer.cornerRadius, 0)

        browser.fullScreen = true
        try await Task.sleep(for: .milliseconds(400))
        XCTAssertFalse(browser.asCards)
        XCTAssertEqual(layer.cornerRadius, Metrics.cardRadius)
        XCTAssertEqual(layer.cornerCurve, .continuous)
        XCTAssertTrue(layer.masksToBounds)

        browser.fullScreen = false
        try await Task.sleep(for: .milliseconds(400))
        XCTAssertEqual(layer.cornerRadius, 0)
        XCTAssertFalse(layer.masksToBounds)
    }
}
