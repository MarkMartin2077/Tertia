//
//  MajorScreenshotsTests.swift
//  TertiaUITests
//
//  Captures one screenshot per major screen with realistic mock data primed
//  via the `-screenshotMockData` launch argument. Output lands in
//  /tmp/tertia-screenshots/major-*.png.
//

import XCTest
import UIKit

final class MajorScreenshotsTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func launchPostOnboarding() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-hasCompletedOnboarding", "1",
            "-screenshotMockData",
            // Bypass the GameKit handshake so the Versus picker doesn't
            // get blocked by the sign-in prompt in the simulator.
            "-mockGameCenterAuth",
            "-colorSchemePreference", "light"
        ]
        app.launch()
        dismissAppleAccountAlert()
        return app
    }

    @MainActor
    private func launchAtOnboarding() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-hasCompletedOnboarding", "0",
            "-colorSchemePreference", "light"
        ]
        app.launch()
        dismissAppleAccountAlert()
        return app
    }

    /// Wait briefly for the deal animation to settle before capturing a game screen.
    private func waitForDealAnimation() {
        Thread.sleep(forTimeInterval: 1.0)
    }

    @MainActor
    private func deviceSuffix() -> String {
        UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "iphone"
    }

    @MainActor
    private func captureForDevice(_ name: String) {
        capture("\(name)-\(deviceSuffix())")
    }

    /// Dismisses the springboard "Apple Account Verification" system alert
    /// that occasionally appears on fresh simulator boots and would otherwise
    /// occlude every screenshot. No-op if the alert isn't present.
    @MainActor
    private func dismissAppleAccountAlert() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let notNow = springboard.buttons["Not Now"]
        if notNow.waitForExistence(timeout: 1) {
            notNow.tap()
        }
    }

    // MARK: - Mode Select & Tabs

    @MainActor
    func testModeSelect() throws {
        let app = launchPostOnboarding()
        XCTAssertTrue(app.staticTexts["Tertia"].waitForExistence(timeout: 3))
        captureForDevice("major-mode-select")
    }

    @MainActor
    func testStatsTab() throws {
        let app = launchPostOnboarding()
        tapTab("Stats", in: app)
        // Mock data populates Daily Puzzle section with a streak
        XCTAssertTrue(app.staticTexts["Daily Puzzle"].waitForExistence(timeout: 3))
        // Give charts a beat to render
        Thread.sleep(forTimeInterval: 0.5)
        captureForDevice("major-stats")
    }

    @MainActor
    func testSettingsTab() throws {
        let app = launchPostOnboarding()
        tapTab("Settings", in: app)
        XCTAssertTrue(app.staticTexts["Theme"].waitForExistence(timeout: 3))
        captureForDevice("major-settings")
    }

    @MainActor
    func testRulesView() throws {
        let app = launchPostOnboarding()
        tapTab("Settings", in: app)
        // The row is below the fold, and the list only loads it once scrolled.
        let howToPlay = app.buttons["How to Play"]
        for _ in 0..<3 where !howToPlay.isHittable { app.swipeUp() }
        howToPlay.tap()
        XCTAssertTrue(app.staticTexts["What is a Trio?"].waitForExistence(timeout: 3))
        captureForDevice("major-rules")
    }

    // MARK: - Interactive onboarding

    @MainActor
    func testOnboardingWelcome() throws {
        let app = launchAtOnboarding()
        XCTAssertTrue(app.staticTexts["Your first trio"].waitForExistence(timeout: 3))
        captureForDevice("major-onboarding-welcome")
    }

    @MainActor
    func testOnboardingReady() throws {
        let app = launchAtOnboarding()
        XCTAssertTrue(app.staticTexts["Your first trio"].waitForExistence(timeout: 3))
        for index in 0..<3 { app.buttons["lessonCard-\(index)"].tap() }
        app.buttons["Try on Your Own"].tap()
        XCTAssertTrue(app.staticTexts["Find a trio"].waitForExistence(timeout: 3))
        captureForDevice("major-onboarding-rule")
        for index in [0, 1, 2] { app.buttons["lessonCard-\(index)"].tap() }
        XCTAssertFalse(app.buttons["Play Classic"].isHittable)
        captureForDevice("major-onboarding-non-sets")
        for index in [1, 4] { app.buttons["lessonCard-\(index)"].tap() }
        XCTAssertTrue(app.buttons["Play Classic"].waitForExistence(timeout: 3))
        captureForDevice("major-onboarding-ready")
    }

    // MARK: - Game Modes

    /// iPad's floating tab bar exposes the same Button twice (cell + view), so
    /// `app.buttons["Stats"]` is ambiguous there. `firstMatch` picks one.
    @MainActor
    private func tapTab(_ name: String, in app: XCUIApplication) {
        app.buttons[name].firstMatch.tap()
    }

    @MainActor
    private func tapMode(_ name: String, in app: XCUIApplication) {
        let button = app.buttons[name]
        if !button.isHittable {
            // Mode list is below the daily hero card; scroll to bring it on-screen.
            app.swipeUp()
        }
        button.tap()
    }

    @MainActor
    func testPracticeGame() throws {
        let app = launchPostOnboarding()
        XCTAssertTrue(app.staticTexts["Tertia"].waitForExistence(timeout: 3))
        tapMode("Practice", in: app)
        XCTAssertTrue(app.staticTexts["Score: 0"].waitForExistence(timeout: 3))
        waitForDealAnimation()
        captureForDevice("major-game-practice")
    }

    @MainActor
    func testNormalGame() throws {
        let app = launchPostOnboarding()
        XCTAssertTrue(app.staticTexts["Tertia"].waitForExistence(timeout: 3))
        tapMode("Classic", in: app)
        XCTAssertTrue(app.staticTexts["Score: 0"].waitForExistence(timeout: 3))
        waitForDealAnimation()
        captureForDevice("major-game-normal")
    }

    @MainActor
    func testTimeAttackGame() throws {
        let app = launchPostOnboarding()
        XCTAssertTrue(app.staticTexts["Tertia"].waitForExistence(timeout: 3))
        tapMode("Time Attack", in: app)
        app.buttons["5 minutes"].tap()
        XCTAssertTrue(app.staticTexts["Score: 0"].waitForExistence(timeout: 3))
        waitForDealAnimation()
        captureForDevice("major-game-time-attack")
    }

    @MainActor
    func testDailyHeroDoneState() throws {
        // Mock data marks today's daily as completed → DailyHeroCard renders
        // its points and streak state with the share button. Captures the
        // Mode Select screen showcasing daily engagement.
        let app = launchPostOnboarding()
        XCTAssertTrue(app.staticTexts["Tertia"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["Share Result"].waitForExistence(timeout: 3))
        captureForDevice("major-daily-done")
    }

    /// The picker reopens on the last choice, so tests select one explicitly.
    /// Each card is a single button, found by the start of its label.
    @MainActor
    private func pickVariant(_ title: String, caption: String, in app: XCUIApplication) {
        let card = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 3))
        card.tap()
        XCTAssertTrue(app.staticTexts[caption].waitForExistence(timeout: 3))
        Thread.sleep(forTimeInterval: 0.5)
    }

    @MainActor
    func testVersusModePicker() throws {
        // Versus hero card → "Choose a Mode" sheet pushes up. Captures the
        // three-variant picker with stat blurbs populated from the mock
        // data (which now includes mixed .normal / .firstTo10 / .coop
        // matches).
        let app = launchPostOnboarding()
        XCTAssertTrue(app.staticTexts["Tertia"].waitForExistence(timeout: 3))
        tapMode("versusChooseModeButton", in: app)
        // Variant cards combine their text into a single accessibility
        // label, so the title texts ("NORMAL" etc.) aren't reachable as
        // separate elements. Wait on the picker's primary CTA instead.
        XCTAssertTrue(app.buttons["Invite a Friend"].waitForExistence(timeout: 3))
        pickVariant("NORMAL", caption: "Pick a friend to play Normal", in: app)
        captureForDevice("major-versus-picker")
    }

    @MainActor
    func testVersusModePickerFirstTo10Selected() throws {
        // Same picker, with First to 10 highlighted — shows the
        // description panel expanded and the accent-tinted action bar.
        let app = launchPostOnboarding()
        XCTAssertTrue(app.staticTexts["Tertia"].waitForExistence(timeout: 3))
        tapMode("versusChooseModeButton", in: app)
        XCTAssertTrue(app.buttons["Invite a Friend"].waitForExistence(timeout: 3))
        pickVariant("NORMAL", caption: "Pick a friend to play Normal", in: app)
        pickVariant("FIRST TO 10", caption: "Pick a friend to play First to 10", in: app)
        captureForDevice("major-versus-picker-firstto10")
    }
}
