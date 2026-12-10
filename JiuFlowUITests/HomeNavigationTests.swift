import XCTest

/// 2026-12-10 member report: tapping home quick actions (フロー / プラン) and
/// videos gave a haptic tick but never navigated. Guard that they push a screen.
final class HomeNavigationTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func testHomeQuickActionsNavigate() throws { try runQuickActions(premium: false) }
    func testHomeQuickActionsNavigateAsPremium() throws { try runQuickActions(premium: true) }

    private func runQuickActions(premium: Bool) throws {
        let app = XCUIApplication()
        LaunchConfig(language: "ja").apply(to: app)
        if premium { app.launchArguments += ["-user_tier", "pro", "-is_premium_user", "YES"] }
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
        for (label, title) in [("フロー", "フロー"), ("プラン", "ゲームプラン")] {
            let btn = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", label)).firstMatch
            XCTAssertTrue(btn.waitForExistence(timeout: 15), "\(label) button missing")
            btn.tap()
            let back = app.navigationBars.buttons.element(boundBy: 0)
            XCTAssertTrue(back.waitForExistence(timeout: 10), "\(label) did not push a screen")
            snap(app, "home_\(label)")
            attachText(app.navigationBars.firstMatch.identifier + " / expected~" + title, name: "nav_\(label)")
            back.tap()
        }
    }
}
