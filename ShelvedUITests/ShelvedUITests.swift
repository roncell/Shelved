import XCTest

/// End-to-end flows through the real UI, driven like a user would.
///
/// UI tests are slow and brittle compared with unit tests, so there are
/// only a few, covering flows that cross several screens and tabs: the
/// wiring unit tests can't see. Everything else is tested at the
/// ViewModel level.
///
/// The app is launched with `-ui-testing`, which swaps in the offline
/// `PreviewCatalog` and an empty in-memory library (`Dependencies.forLaunch`).
/// No network, and every test starts from a clean slate.
///
/// XCTest, not Swift Testing: Swift Testing doesn't drive UI yet.
final class ShelvedUITests: XCTestCase {
    /// Must match `Dependencies.uiTestingArgument`. UI tests run in a separate
    /// process and can't import the app, so the string is repeated here.
    private static let uiTestingArgument = "-ui-testing"

    override func setUp() {
        continueAfterFailure = false
    }

    /// The Phase 5 flow: search → add to shelf → appears in Library.
    @MainActor
    func testAddedBookAppearsInLibrary() {
        let app = launch()

        app.tabBars.buttons["Search"].tap()
        let searchField = app.searchFields.firstMatch
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        searchField.tap()
        searchField.typeText("dune")

        element(in: app, labelStartingWith: "Dune").tap()
        let addButton = app.buttons["Add to Shelf"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 5))
        addButton.tap()
        app.buttons["Want to Read"].tap()

        app.tabBars.buttons["Library"].tap()
        element(in: app, labelStartingWith: "Want to Read").tap()

        XCTAssertTrue(element(in: app, labelStartingWith: "Dune").exists)
    }

    @MainActor
    func testRetappingTabPopsToRoot() {
        let app = launch()

        app.tabBars.buttons["Search"].tap()
        let searchField = app.searchFields.firstMatch
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        searchField.tap()
        searchField.typeText("dune")
        element(in: app, labelStartingWith: "Dune").tap()
        XCTAssertTrue(app.buttons["Add to Shelf"].waitForExistence(timeout: 5))

        app.tabBars.buttons["Search"].tap()

        XCTAssertTrue(app.navigationBars["Search"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Add to Shelf"].exists)
    }

    /// Phase 8: a shelved:// link opens the item on the Home tab.
    @MainActor
    func testDeepLinkOpensItem() throws {
        let app = launch()
        let url = try XCTUnwrap(URL(string: "shelved://item/openlibrary:work:OL893414W"))

        app.open(url)

        XCTAssertTrue(app.buttons["Add to Shelf"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.tabBars.buttons["Home"].isSelected)
    }

    @MainActor
    func testCreatedShelfAppearsInMyShelves() {
        let app = launch()

        app.tabBars.buttons["Library"].tap()
        app.buttons["New Shelf"].tap()
        let nameField = app.alerts.textFields.firstMatch
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        nameField.typeText("Book Club")
        app.alerts.buttons["Create"].tap()

        XCTAssertTrue(element(in: app, labelStartingWith: "Book Club").exists)
    }

    /// Phase 5.5: search → series card → add the whole series → Library.
    @MainActor
    func testAddingASeriesFillsWantTo() {
        let app = launch()

        app.tabBars.buttons["Search"].tap()
        let searchField = app.searchFields.firstMatch
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        searchField.tap()
        searchField.typeText("dune")

        // The card reads "Series, Dune, 3 books", so it doesn't clash with the "Dune" result row.
        element(in: app, labelStartingWith: "Series").tap()
        element(in: app, labelStartingWith: "Add").tap()

        app.tabBars.buttons["Library"].tap()
        element(in: app, labelStartingWith: "Want to Read").tap()

        XCTAssertTrue(element(in: app, labelStartingWith: "Dune Messiah").exists)
    }

    /// Phase 8 accessibility pass: Xcode's audit (contrast, Dynamic Type
    /// clipping, labels, hit areas…) on every tab, with something saved so
    /// the screens aren't just empty states.
    @MainActor
    func testScreensPassAccessibilityAudit() throws {
        let app = launch()

        // Save Dune to In Progress so Home, Library and Stats have content.
        app.tabBars.buttons["Search"].tap()
        let searchField = app.searchFields.firstMatch
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        searchField.tap()
        searchField.typeText("dune")
        element(in: app, labelStartingWith: "Dune").tap()
        let addButton = app.buttons["Add to Shelf"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 5))
        addButton.tap()
        app.buttons["In Progress"].tap()
        XCTAssertTrue(element(in: app, labelStartingWith: "In Progress").exists)
        // Detail's list rows drew "may be clipped" reports that moved between
        // rows from run to run, though a screenshot at the largest size shows
        // nothing clipped. Only this screen skips clipping reports.
        try audit(app, screen: "Detail", skippingClippingReports: true)

        for tab in ["Home", "Search", "Library", "Stats", "Settings"] {
            // Twice: the second tap pops to the tab's root (Search still has Dune pushed).
            app.tabBars.buttons[tab].tap()
            app.tabBars.buttons[tab].tap()
            XCTAssertTrue(app.navigationBars[tab].waitForExistence(timeout: 5))
            try audit(app, screen: tab)
        }
    }

    /// Backs up the audit skip above: rows on the detail screen must get
    /// clearly taller at the largest accessibility text size.
    @MainActor
    func testDetailRowsGrowWithDynamicType() {
        func rowHeights(textSize: String) -> [String: CGFloat] {
            let app = XCUIApplication()
            app.launchArguments = [Self.uiTestingArgument, "-UIPreferredContentSizeCategoryName", textSize]
            app.launch()
            defer { app.terminate() }
            app.tabBars.buttons["Search"].tap()
            let searchField = app.searchFields.firstMatch
            XCTAssertTrue(searchField.waitForExistence(timeout: 5))
            searchField.tap()
            searchField.typeText("dune")
            element(in: app, labelStartingWith: "Dune").tap()
            let addButton = app.buttons["Add to Shelf"]
            XCTAssertTrue(addButton.waitForExistence(timeout: 5))
            addButton.tap()
            app.buttons["In Progress"].tap()

            var heights: [String: CGFloat] = [:]
            for label in ["Edit", "Frank Herbert"] {
                let row = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
                var swipes = 0
                while !row.exists, swipes < 8 {   // big text pushes rows off screen
                    app.swipeUp()
                    swipes += 1
                }
                heights[label] = row.frame.height
            }
            return heights
        }

        let regular = rowHeights(textSize: "UICTContentSizeCategoryL")
        let largest = rowHeights(textSize: "UICTContentSizeCategoryAccessibilityXXXL")
        for (label, height) in regular {
            XCTAssertGreaterThan(largest[label] ?? 0, height * 1.5, "“\(label)” didn't grow with Dynamic Type")
        }
    }

    // MARK: - Helpers

    @MainActor
    private func isUnderBars(_ element: XCUIElement) -> Bool {
        let app = XCUIApplication()
        let bars = [app.tabBars.firstMatch, app.navigationBars.firstMatch].filter(\.exists).map(\.frame)
        return bars.contains { $0.intersects(element.frame) }
    }

    /// Runs the audit and fails once per issue, naming the screen and the
    /// element ("Contrast nearly passed" alone doesn't say where to look).
    @MainActor
    private func audit(_ app: XCUIApplication, screen: String, skippingClippingReports: Bool = false) throws {
        try app.performAccessibilityAudit { issue in
            // Text scrolled under the translucent navigation and tab bars is
            // measured through their blur. Verified on the detail screen: the
            // same issue moved with scroll position, and even the black
            // summary text "failed" while it sat under the tab bar. So a
            // contrast issue is skipped only when its element is unknown or
            // overlaps a bar; contrast anywhere else, and every other kind
            // of issue, still fails the test.
            if issue.auditType == .contrast, issue.element.map(self.isUnderBars) ?? true {
                return true
            }
            // "Dynamic Type partially unsupported" is reported for SwiftUI list
            // text that does scale: rows measured 52 → 93 and 52 → 155 pt, and
            // headers render several times larger at the largest size.
            // `testDetailRowsGrowWithDynamicType` measures scaling instead.
            if issue.auditType == .dynamicType, issue.compactDescription.localizedCaseInsensitiveContains("partially") {
                return true
            }
            if skippingClippingReports, issue.auditType == .textClipped {
                return true
            }
            let element = issue.element.map { "\($0.elementType) “\($0.label)”" } ?? "no element"
            XCTFail("\(screen): \(issue.compactDescription): \(element). \(issue.detailedDescription)")
            // Some issues come without an element; a screenshot shows where.
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "\(screen) – \(issue.compactDescription)"
            shot.lifetime = .keepAlways
            self.add(shot)
            return true   // reported above, with context
        }
    }

    @MainActor
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [Self.uiTestingArgument]
        app.launch()
        return app
    }

    /// Rows read as one combined label ("Dune, Frank Herbert, 1965"), so
    /// match the start rather than the whole string. Waits for it to appear.
    @MainActor
    private func element(in app: XCUIApplication, labelStartingWith prefix: String) -> XCUIElement {
        let element = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", prefix))
            .firstMatch
        XCTAssertTrue(element.waitForExistence(timeout: 5), "No element starting with “\(prefix)”")
        return element
    }
}
