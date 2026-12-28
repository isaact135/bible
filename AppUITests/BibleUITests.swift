import XCTest

/// Walks the main screens and keeps a screenshot of each.
final class BibleUITests: XCTestCase {
    @MainActor private var app: XCUIApplication!

    @MainActor override func setUp() async throws {
        continueAfterFailure = false
        // The simulator stays sideways if a test fails while it is turned.
        XCUIDevice.shared.orientation = .portrait
        app = XCUIApplication()
        app.launchArguments = ["-today", "2026-12-24", "-resetLibrary", "YES"]
    }

    @MainActor func testReadingTheVerseOfTheDay() {
        app.launch()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'Be still, and know that I am God'")).firstMatch.waitForExistence(timeout: 20))
        capture("today")

        app.buttons["Read Psalm 46"].tap()
        let verse = app.buttons["verse-10"]
        XCTAssertTrue(verse.waitForExistence(timeout: 5))
        XCTAssertTrue(verse.isHittable, "The chapter should open at the verse of the day")
        capture("reading")

        verse.tap()
        XCTAssertTrue(app.buttons["Save Verse"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["Save Verse"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Remove from Saved"].firstMatch.waitForExistence(timeout: 5))
        capture("verse-selected")

        app.buttons["Translation: King James Version"].tap()
        XCTAssertTrue(app.navigationBars["Translation"].waitForExistence(timeout: 5))
        capture("translation")
    }

    @MainActor func testSelectingSeveralVerses() {
        app.launch()
        let read = app.buttons["Read Psalm 46"]
        XCTAssertTrue(read.waitForExistence(timeout: 20))
        read.tap()
        XCTAssertTrue(app.buttons["verse-10"].waitForExistence(timeout: 5))
        app.buttons["verse-10"].tap()
        app.buttons["verse-8"].tap()
        expectSelection("Psalm 46:8, 10")
        app.buttons["verse-9"].tap()
        expectSelection("Psalm 46:8–10")
        app.buttons["Save Verses"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Remove from Saved"].firstMatch.waitForExistence(timeout: 5))
        capture("verses-selected")

        app.buttons["verse-9"].tap()
        expectSelection("Psalm 46:8, 10")
        app.buttons["Clear Selection"].tap()
        XCTAssertTrue(app.staticTexts["selected-verses"].waitForNonExistence(timeout: 5))
        XCTAssertFalse(app.buttons["verse-10"].isSelected)
    }

    @MainActor func testChoosingAChapter() {
        app.launch()
        openTab("Bible")
        XCTAssertTrue(app.staticTexts["Genesis"].waitForExistence(timeout: 5))
        app.staticTexts["Genesis"].tap()
        XCTAssertTrue(app.buttons["Genesis 1"].waitForExistence(timeout: 5))
        capture("bible")
        app.buttons["Genesis 1"].tap()
        XCTAssertTrue(app.buttons["verse-1"].waitForExistence(timeout: 5))
        capture("bible-chapter")

        XCTAssertFalse(app.buttons["verse-27"].isHittable)
        app.buttons["Go to Verse"].tap()
        let number = app.buttons["Verse 27"]
        XCTAssertTrue(number.waitForExistence(timeout: 5))
        capture("verse-picker")
        number.tap()
        expectSelection("Genesis 1:27")
        XCTAssertTrue(app.buttons["verse-27"].isHittable, "The chapter should scroll to the chosen verse")
        capture("verse-chosen")
    }

    @MainActor func testFollowingAPlan() {
        app.launch()
        openTab("Plans")
        let plan = app.buttons.containing(NSPredicate(format: "label CONTAINS 'Psalms in 30 days'")).firstMatch
        XCTAssertTrue(plan.waitForExistence(timeout: 5))
        capture("plans")
        plan.tap()
        XCTAssertTrue(app.buttons["Start Plan"].waitForExistence(timeout: 5))
        capture("plan-start")
        app.buttons["Start Plan"].tap()
        let mark = app.buttons["Mark Day 1 as Read"]
        XCTAssertTrue(mark.waitForExistence(timeout: 5))
        for _ in 0..<4 where !mark.isHittable { app.swipeUp() }
        mark.tap()
        XCTAssertTrue(app.buttons["Mark Day 2 as Read"].waitForExistence(timeout: 5))
        capture("plan")
    }

    @MainActor func testSearching() {
        app.launch()
        openTab("Search")
        XCTAssertTrue(app.staticTexts["Refuge"].firstMatch.waitForExistence(timeout: 5))
        capture("search")
        app.staticTexts["Refuge"].firstMatch.tap()
        let count = app.staticTexts.containing(NSPredicate(format: "label ENDSWITH 'verses'")).firstMatch
        XCTAssertTrue(count.waitForExistence(timeout: 10))
        capture("search-results")
    }

    /// Wide, short pages are where pictures are most easily cut off.
    @MainActor func testPicturesOnASidewaysPhone() {
        XCUIDevice.shared.orientation = .landscapeLeft
        app.launch()
        openTab("Search")
        XCTAssertTrue(app.searchFields["Search the Bible"].firstMatch.waitForExistence(timeout: 5))
        capture("sideways-search")
        // The topics start below the picture and aren't loaded until they are near the screen.
        let topic = app.staticTexts["Refuge"].firstMatch
        // Swiping the app itself starts from where its middle was upright, which is the title bar here.
        for _ in 0..<3 where !topic.exists { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertTrue(topic.exists)
        capture("sideways-topics")
        openTab("Plans")
        let plan = app.buttons.containing(NSPredicate(format: "label CONTAINS 'Psalms in 30 days'")).firstMatch
        XCTAssertTrue(plan.waitForExistence(timeout: 5))
        capture("sideways-plans")
        plan.tap()
        XCTAssertTrue(app.buttons["Start Plan"].waitForExistence(timeout: 5))
        capture("sideways-plan")
    }

    @MainActor func testSearchingForAReference() {
        app.launch()
        openTab("Search")
        let field = app.searchFields["Search the Bible"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertTrue(field.isHittable, "The search field should be on the screen")
        field.tap()
        field.typeText("John 3:16")
        let link = app.buttons["Go to John 3:16"]
        XCTAssertTrue(link.waitForExistence(timeout: 5))
        capture("search-reference")
        link.tap()
        XCTAssertTrue(app.buttons["verse-16"].waitForExistence(timeout: 5))
    }

    @MainActor func testFindingASavedVerseInTheDark() {
        app.launchArguments += ["-dark", "YES"]
        app.launch()
        let save = app.buttons["Save Verse"].firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 20))
        save.tap()
        capture("dark-today")
        app.buttons["Read Psalm 46"].tap()
        XCTAssertTrue(app.buttons["verse-10"].waitForExistence(timeout: 5))
        capture("dark-reading")
        openTab("Bible")
        app.staticTexts["Saved Verses"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Remove Psalm 46:10 from Saved"].waitForExistence(timeout: 5))
        capture("dark-saved")
    }

    @MainActor private func openTab(_ name: String) {
        let tab = app.tabBars.buttons[name].firstMatch
        // iPhone Duo has no tab bar, so waiting for one there would use up the whole timeout.
        let button = app.buttons[name].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 20))
        (tab.exists ? tab : button).tap()
    }

    @MainActor private func expectSelection(_ title: String) {
        let bar = app.staticTexts.matching(NSPredicate(format: "identifier == 'selected-verses' AND label == %@", title))
        XCTAssertTrue(bar.firstMatch.waitForExistence(timeout: 5), "The bar should name \(title)")
    }

    @MainActor private func capture(_ name: String) {
        // Let navigation and glass animations settle.
        Thread.sleep(forTimeInterval: 1)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
