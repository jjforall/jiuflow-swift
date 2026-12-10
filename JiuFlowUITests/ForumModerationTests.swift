import XCTest

/// App Store guideline 1.2: user-generated content needs a way to report posts and
/// block users. Uses the live forum list (needs network).
final class ForumModerationTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func testReportAndBlockFromThread() throws {
        let app = XCUIApplication()
        LaunchConfig(language: "ja").apply(to: app)
        app.launchArguments += ["--ui-test-forum", "-forum_blocked_authors", "()"]
        app.launch()

        // Open a non-pinned thread (the pinned one is the operator's welcome post).
        let thread = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "サドル")).firstMatch
        XCTAssertTrue(thread.waitForExistence(timeout: 20), "forum list did not load")
        let threadLabel = thread.label
        thread.tap()

        // ⋯ → 通報する → reason dialog
        let menu = app.buttons["forumModerationMenu"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 10), "moderation menu missing on thread")
        menu.tap()
        let report = app.buttons["通報する"]
        XCTAssertTrue(report.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["このユーザーをブロック"].exists)
        snap(app, "forum_menu")
        report.tap()
        XCTAssertTrue(app.buttons["スパム・宣伝"].waitForExistence(timeout: 5), "report reasons not shown")
        XCTAssertTrue(app.buttons["誹謗中傷・嫌がらせ"].exists)
        snap(app, "forum_report_reasons")
        // Dismiss without sending (a real report would notify the operator).
        let cancel = app.buttons["キャンセル"].firstMatch
        if cancel.exists { cancel.tap() } else {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85)).tap()
        }
        XCTAssertTrue(app.buttons["スパム・宣伝"].waitForNonExistence(timeout: 5))

        // ⋯ → ブロック → confirm → back to list without that thread
        menu.tap()
        app.buttons["このユーザーをブロック"].tap()
        let confirm = app.alerts.buttons["ブロック"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "block confirmation missing")
        snap(app, "forum_block_confirm")
        confirm.tap()

        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: app.buttons[threadLabel], handler: nil)
        waitForExpectations(timeout: 10)
        XCTAssertTrue(app.buttons["ブロック中のユーザー"].waitForExistence(timeout: 5), "unblock menu missing")
        snap(app, "forum_after_block")

        // Unblock restores it.
        app.buttons["ブロック中のユーザー"].tap()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "ブロックをすべて解除")).firstMatch.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "サドル")).firstMatch.waitForExistence(timeout: 5))
    }
}
