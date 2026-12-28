//
//  TutorialAnalytics.swift
//  Tertia
//
//  Created by Mark Martin on 5/18/26.
//

import Foundation
import Observation
import OSLog

/// Captures the six tutorial-funnel events needed to answer "is the
/// tutorial working?" — entry, per-puzzle reach, per-puzzle wrong picks,
/// skip point, completion, and post-completion mode choice.
///
/// Currently logs via `OSLog` only. Swap in a real telemetry SDK
/// (TelemetryDeck / PostHog / CloudKit) by implementing the `send` method;
/// no call-site changes needed.
@MainActor
@Observable
final class TutorialAnalytics {
    private let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.markmartin89.Tertia",
        category: "TutorialAnalytics"
    )

    /// Where a tutorial run originated. Lets the funnel separate
    /// auto-launched first-run cohorts from voluntary re-entries.
    /// Conforms to `Identifiable` so callers can drive a SwiftUI
    /// `fullScreenCover(item:)` directly off the source.
    enum Source: String, Identifiable {
        case firstRunAutoLaunch
        case modeSelectTap
        case settingsReplay

        var id: String { rawValue }
    }

    /// What the player picked at the completion sheet.
    enum CompletionChoice: String {
        case playNormal, practice
        case backToMenu
    }

    // MARK: - Public API

    /// Fired when `TutorialView` appears.
    func tutorialStarted(source: Source) {
        send(name: "tutorial_started", params: ["source": source.rawValue])
    }

    /// Fired on advance to puzzle `n` (1-based). Includes the initial
    /// puzzle 1 reach so the funnel has a baseline.
    func puzzleReached(_ n: Int) {
        send(name: "tutorial_puzzle_reached", params: ["puzzle": "\(n)"])
    }

    /// Fired on each wrong-pick verdict. `attemptNumber` is 1-based for
    /// the count of wrong attempts on this specific puzzle in this run.
    func puzzleWrong(_ n: Int, attemptNumber: Int) {
        send(name: "tutorial_puzzle_wrong", params: [
            "puzzle": "\(n)",
            "attempt": "\(attemptNumber)"
        ])
    }

    /// Fired when the player confirms skip. `at` is the 1-based puzzle
    /// they were on when they skipped.
    func tutorialSkipped(at n: Int) {
        send(name: "tutorial_skipped", params: ["puzzle": "\(n)"])
    }

    /// Fired when the capstone is solved and the completion sheet would
    /// present.
    func tutorialCompleted() {
        send(name: "tutorial_completed", params: [:])
    }

    /// Fired when the player taps a button on the completion sheet.
    func completionChoice(_ choice: CompletionChoice) {
        send(name: "tutorial_completion_choice", params: ["choice": choice.rawValue])
    }

    // MARK: - Sink

    /// Single funnel for all events. Replace the body with a real SDK call
    /// (e.g., `TelemetryManager.send(name, with: params)`) when the
    /// vendor decision is made — call sites don't change.
    private func send(name: String, params: [String: String]) {
        if params.isEmpty {
            logger.info("event=\(name, privacy: .public)")
        } else {
            let formatted = params
                .sorted(by: { $0.key < $1.key })
                .map { "\($0.key)=\($0.value)" }
                .joined(separator: " ")
            logger.info("event=\(name, privacy: .public) \(formatted, privacy: .public)")
        }
    }
}
