import XCTest

/// F-1 Smoke: the app launches, all tabs exist and each root screen renders.
final class SmokeTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = true
    }

    func testAllTabsRenderJa() throws {
        let app = launchApp(LaunchConfig(language: "ja"))
        let labels = TabLabels.all("ja")

        // Exactly 5 tabs; all are directly visible in the tab bar (no "More" overflow).
        XCTAssertEqual(app.tabBars.firstMatch.buttons.count, 5, "Tab bar must have exactly 5 items")
        for l in labels {
            XCTAssertTrue(app.tabBars.buttons[l].exists, "Tab '\(l)' missing (ja)")
        }

        // Home
        XCTAssertTrue(app.navigationBars["JiuFlow"].waitForExistence(timeout: 10), "Home nav title 'JiuFlow'")
        snap(app, "01_home_ja")

        // Learn (segmented: フロー/動画/プラン)
        tapTab(app, TabLabels.learn("ja"))
        let seg = app.segmentedControls.firstMatch
        XCTAssertTrue(seg.waitForExistence(timeout: 5), "Learn segmented control")
        XCTAssertEqual(seg.buttons.count, 3, "Learn should have 3 segments")
        snap(app, "02_learn_flow_ja")
        seg.buttons["動画"].tap()
        XCTAssertTrue(seg.buttons["動画"].isSelected)
        snap(app, "03_learn_videos_ja")
        seg.buttons["プラン"].tap()
        XCTAssertTrue(seg.buttons["プラン"].isSelected)
        snap(app, "04_learn_plans_ja")

        // Train
        tapTab(app, TabLabels.train("ja"))
        XCTAssertTrue(app.staticTexts["トレーニング"].waitForExistence(timeout: 5), "Train header")
        XCTAssertTrue(app.buttons["ラウンドを開始"].exists || app.staticTexts["ラウンドを開始"].exists,
                      "Manual 'ラウンドを開始' entry point must exist when no HR device")
        snap(app, "05_train_ja")

        // My Page
        tapTab(app, TabLabels.mypage("ja"))
        XCTAssertTrue(app.navigationBars["マイページ"].waitForExistence(timeout: 5), "My Page nav title")
        snap(app, "06_mypage_ja")

        // Back to Home keeps state
        tapTab(app, TabLabels.home("ja"))
        XCTAssertTrue(app.navigationBars["JiuFlow"].waitForExistence(timeout: 5))
    }

    func testFloatingLogButtonExistsAndDoesNotOverlapFeedbackButton() throws {
        let app = launchApp()
        let fab = app.buttons["quickLogFab"]
        XCTAssertTrue(fab.waitForExistence(timeout: 5), "Floating + (quickLogFab) must exist")
        XCTAssertTrue(fab.isHittable, "FAB must be hittable")

        // Design: FAB sits bottom-trailing just above the tab bar and never covers a tab item
        // (it used to float over the centre 動画 tab and swallow its taps).
        let screen = app.frame
        XCTAssertGreaterThan(fab.frame.midX, screen.width * 0.7, "FAB should be at the trailing edge")
        XCTAssertGreaterThan(fab.frame.minY, screen.height * 0.7, "FAB should sit near the bottom")
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.exists)
        for tab in tabBar.buttons.allElementsBoundByIndex {
            XCTAssertFalse(tab.frame.intersects(fab.frame), "FAB overlaps tab \(tab.label)")
        }
        // The centre tab must be reachable.
        let videos = tabBar.buttons.element(boundBy: 2)
        XCTAssertTrue(videos.isHittable)
        videos.tap()
        XCTAssertTrue(videos.isSelected, "動画 tab did not select")
        let feedback = app.buttons["feedbackButton"].firstMatch
        if feedback.exists { XCTAssertFalse(feedback.frame.intersects(fab.frame)) }
        snap(app, "07_home_fab")
    }

    func testLaunchPerformance() throws {
        // Design KPI: cold-ish launch to first frame. Runs 5 iterations.
        let app = XCUIApplication()
        LaunchConfig().apply(to: app)
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            app.launch()
        }
    }
}
