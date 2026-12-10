import XCTest

/// Web (Stripe) subscribers have no Apple IAP purchase. The plan card must use the
/// server-synced tier (UserDefaults `user_tier` / `is_premium_user`) so they don't
/// see "フリープラン" while paying.
final class SubscriptionPlanCardTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(tier: String, premium: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "--ui-test-subscription-plan",
            "-user_tier", tier,
            "-is_premium_user", premium ? "YES" : "NO",
        ]
        app.launch()
        return app
    }

    func testWebProSubscriberSeesProNotFree() {
        let app = launch(tier: "pro", premium: true)
        let name = app.staticTexts["currentPlanName"]
        XCTAssertTrue(name.waitForExistence(timeout: 15))
        XCTAssertTrue(name.label.contains("PRO"), "label=\(name.label)")
        XCTAssertTrue(app.staticTexts["webSubscriptionNote"].exists)
    }

    func testWebBlackBeltSubscriberSeesBlackBelt() {
        let app = launch(tier: "blackbelt", premium: true)
        let name = app.staticTexts["currentPlanName"]
        XCTAssertTrue(name.waitForExistence(timeout: 15))
        XCTAssertTrue(name.label.contains("BLACK BELT"), "label=\(name.label)")
    }

    func testFreeUserStillSeesFreePlan() {
        let app = launch(tier: "free", premium: false)
        let name = app.staticTexts["currentPlanName"]
        XCTAssertTrue(name.waitForExistence(timeout: 15))
        XCTAssertFalse(name.label.contains("PRO"), "label=\(name.label)")
        XCTAssertFalse(app.staticTexts["webSubscriptionNote"].exists)
    }
}
