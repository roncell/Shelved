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
        // Detail is the long scrolling screen where the false reports below
        // were observed and checked (screenshot at the largest size, scroll
        // experiments). The skips are limited to it, and to Stats for one kind.
        try audit(app, screen: "Detail", known: [.contrastWithoutElement, .clipping])

        for tab in ["Home", "Search", "Library", "Stats", "Settings"] {
            // Twice: the second tap pops to the tab's root (Search still has Dune pushed).
            app.tabBars.buttons[tab].tap()
            app.tabBars.buttons[tab].tap()
            XCTAssertTrue(app.navigationBars[tab].waitForExistence(timeout: 5))
            // Search keeps the keyboard up from typing "dune". Submit, like a
            // user would: with it up, rows behind it were measured against its
            // translucent backdrop and its suggestion bar drew reports of its own.
            if app.keyboards.firstMatch.exists {
                app.typeText("\n")
            }
            // Stats is the other long scrolling list: it intermittently drew the
            // same element-less "contrast nearly passed" as Detail.
            try audit(app, screen: tab, known: tab == "Stats" ? [.contrastWithoutElement] : [])
        }
    }

    /// Backs up the audit skips above: Detail rows, a Stats header and a Settings footer must get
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
            func measure(_ label: String) {
                let row = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
                var swipes = 0
                while !row.exists, swipes < 8 {   // big text pushes rows off screen
                    app.swipeUp()
                    swipes += 1
                }
                heights[label] = row.frame.height
            }
            // Rows on each screen type where the audit drew a "partially
            // unsupported" report: Detail rows, a Stats header, a Settings footer.
            measure("Edit")
            measure("Frank Herbert")
            app.tabBars.buttons["Stats"].tap()
            measure("Library by kind")
            app.tabBars.buttons["Settings"].tap()
            measure("Frees space used by downloaded covers. Your library isn't affected.")
            return heights
        }

        let regular = rowHeights(textSize: "UICTContentSizeCategoryL")
        let largest = rowHeights(textSize: "UICTContentSizeCategoryAccessibilityXXXL")
        for (label, height) in regular {
            XCTAssertGreaterThan(largest[label] ?? 0, height * 1.5, "“\(label)” didn't grow with Dynamic Type")
        }
    }

    // MARK: - Helpers

    /// Audit reports checked by hand and found false, per screen. See
    /// `testScreensPassAccessibilityAudit` and the decision log.
    enum KnownAuditIssue {
        /// Contrast with no element attached: text under the translucent bars.
        case contrastWithoutElement
        /// "May be clipped" on list rows a screenshot shows aren't clipped.
        case clipping
    }

    /// Content scrolled partly under a bar, measured through the blur. A
    /// control *inside* a bar (tab items, toolbar buttons) doesn't count:
    /// those are ours to get right.
    @MainActor
    private func isContentUnderBar(_ element: XCUIElement) -> Bool {
        let app = XCUIApplication()
        let bars = [app.tabBars.firstMatch, app.navigationBars.firstMatch].filter(\.exists).map(\.frame)
        return bars.contains { $0.intersects(element.frame) && !$0.contains(element.frame) }
    }

    /// Runs the audit and fails once per issue, naming the screen and the
    /// element ("Contrast nearly passed" alone doesn't say where to look).
    @MainActor
    private func audit(_ app: XCUIApplication, screen: String, known: Set<KnownAuditIssue>) throws {
        try app.performAccessibilityAudit { issue in
            // The system keyboard (left up by an earlier search) isn't ours:
            // e.g. its suggestion-bar cells have no descriptions.
            let keyboard = app.keyboards.firstMatch
            if let element = issue.element, keyboard.exists, keyboard.frame.intersects(element.frame) {
                return true
            }
            // Text scrolled under the translucent bars is measured through
            // their blur. Verified on Detail: the issue moved with scroll
            // position, and plain black text "failed" under the tab bar.
            if issue.auditType == .contrast {
                if let element = issue.element {
                    if self.isContentUnderBar(element) { return true }
                } else if known.contains(.contrastWithoutElement) {
                    return true
                }
            }
            // Reported for SwiftUI list text that does scale (rows 52 → 93 and
            // 52 → 155 pt). `testDetailRowsGrowWithDynamicType` measures instead.
            // Seen on Detail, Stats and Settings, moving between runs, so it's
            // skipped everywhere; the growth test measures a row on each.
            if issue.auditType == .dynamicType,
               issue.compactDescription.localizedCaseInsensitiveContains("partially") {
                return true
            }
            if known.contains(.clipping), issue.auditType == .textClipped {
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
        // English, whatever the simulator's language: tests find elements by their English labels.
        app.launchArguments = [Self.uiTestingArgument, "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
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
