//
//  StatsView.swift
//  Tertia
//
//  Created by Mark Martin on 4/28/26.
//
//  Top-level Stats tab. Composes the per-mode section views (Daily,
//  Time Attack, Versus, Classic Pace) into a single scroll view. Section
//  views and their helpers live alongside this file in `Stats/`.
//

import SwiftUI

struct StatsView: View {
    @Environment(HighScoreStore.self) private var highScoreStore
    @Environment(DailyStore.self) private var dailyStore
    @Environment(GameSessionStore.self) private var sessionStore
    @Environment(VersusStore.self) private var versusStore

    let onPlay: (GameMode) -> Void

    var body: some View {
        StatsBody(
            viewModel: StatsViewModel(
                highScoreStore: highScoreStore,
                dailyStore: dailyStore,
                sessionStore: sessionStore,
                versusStore: versusStore
            ),
            onPlay: onPlay
        )
    }
}

private struct StatsBody: View {
    let viewModel: StatsViewModel
    let onPlay: (GameMode) -> Void

    var body: some View {
        NavigationStack {
            StatsScroll(viewModel: viewModel, onPlay: onPlay)
                .boardBackground()
                .navigationTitle("Stats")
        }
    }
}

private struct StatsScroll: View {
    let viewModel: StatsViewModel
    let onPlay: (GameMode) -> Void

    private var isCompletelyEmpty: Bool {
        !viewModel.hasDailyHistory && !viewModel.hasAnyTimedRuns
            && !viewModel.hasVersusHistory && viewModel.classicPaceHistory.isEmpty
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                if isCompletelyEmpty {
                    StatsWelcomeBanner(onPlay: onPlay)
                }

                if !isCompletelyEmpty {
                    DailySection(viewModel: viewModel)
                }

                MasterySection()

                if !isCompletelyEmpty {
                    TimeAttackSection(viewModel: viewModel)

                    VersusSection(viewModel: viewModel)

                    ClassicPaceSection(viewModel: viewModel)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 20)
        }
    }
}

/// Ephemeral, isolated UserDefaults for previews. The default
/// `UserDefaults.standard` is shared across every preview run AND with the
/// simulator app, so without isolation the "Empty" preview loads whatever
/// data was left behind by a prior "Populated" run, and "Populated" keeps
/// appending across reloads. A unique-suite transient defaults sidesteps
/// both problems.
private func ephemeralDefaults() -> UserDefaults {
    let suiteName = "preview.tertia.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName) ?? .standard
    defaults.removePersistentDomain(forName: suiteName)
    return defaults
}

#Preview("Empty") {
    let defaults = ephemeralDefaults()
    return StatsView(onPlay: { _ in })
        .environment(HighScoreStore(userDefaults: defaults))
        .environment(DailyStore(userDefaults: defaults))
        .environment(GameSessionStore(userDefaults: defaults))
        .environment(VersusStore(userDefaults: defaults))
        .environment(GameCenterService())
}

#Preview("Populated") {
    let defaults = ephemeralDefaults()
    let highScores = HighScoreStore(userDefaults: defaults)
    let calendar = Calendar.current
    for offset in 0..<10 {
        let date = calendar.date(byAdding: .day, value: -offset, to: .now) ?? .now
        highScores.record(score: Int.random(in: 4...14), durationSeconds: 300, date: date)
    }
    let daily = DailyStore(userDefaults: defaults)
    let sessions = GameSessionStore(userDefaults: defaults)
    for offset in 0..<10 {
        let date = calendar.date(byAdding: .day, value: -offset, to: .now) ?? .now
        sessions.record(GameSessionRecord(
            mode: offset.isMultiple(of: 2) ? .normal : .daily,
            durationSeconds: Double.random(in: 90...360),
            trioCount: Int.random(in: 4...20),
            date: date
        ))
    }
    let versus = VersusStore(userDefaults: defaults)
    // Mix of variants + outcomes. Every match except the forfeit gets a
    // synthetic claim history so the Stats tab demonstrates the
    // tap-to-review affordance (chevron + working sheet). The forfeit
    // stays empty so the disabled-row state is visible too.
    struct PreviewMatch {
        let outcome: VersusOutcome
        let opponent: String
        let variant: VersusVariant
        let claims: Int
    }
    let previewMatches: [PreviewMatch] = [
        PreviewMatch(outcome: .win,     opponent: "Casey",  variant: .firstTo10, claims: 6),
        PreviewMatch(outcome: .win,     opponent: "Jordan", variant: .normal,    claims: 5),
        PreviewMatch(outcome: .loss,    opponent: "Riley",  variant: .firstTo10, claims: 7),
        PreviewMatch(outcome: .draw,    opponent: "Sam",    variant: .normal,    claims: 4),
        PreviewMatch(outcome: .win,     opponent: "Kat",    variant: .firstTo10, claims: 8),
        PreviewMatch(outcome: .forfeit, opponent: "Mark",   variant: .normal,    claims: 0),
        PreviewMatch(outcome: .win,     opponent: "Casey",  variant: .firstTo10, claims: 6),
        PreviewMatch(outcome: .loss,    opponent: "Jordan", variant: .normal,    claims: 5)
    ]
    for (offset, previewMatch) in previewMatches.enumerated() {
        let date = calendar.date(byAdding: .day, value: -offset, to: .now) ?? .now
        let history = makePreviewClaimHistory(
            opponentName: previewMatch.opponent,
            localWins: previewMatch.outcome == .win,
            claimCount: previewMatch.claims
        )
        let lastEvent = history.last
        versus.record(VersusMatchRecord(
            date: date,
            opponentDisplayName: previewMatch.opponent,
            yourScore: lastEvent?.hostScoreAfter ?? Int.random(in: 12...30),
            opponentScore: lastEvent?.guestScoreAfter ?? Int.random(in: 12...30),
            yourTrios: lastEvent?.hostTriosAfter ?? Int.random(in: 6...14),
            opponentTrios: lastEvent?.guestTriosAfter ?? Int.random(in: 6...14),
            outcome: previewMatch.outcome,
            variant: previewMatch.variant,
            wasHost: true,
            claimHistory: history
        ))
    }
    return StatsView(onPlay: { _ in })
        .environment(highScores)
        .environment(daily)
        .environment(sessions)
        .environment(versus)
        .environment(GameCenterService())
}

/// Builds a synthetic claim history for `StatsView`'s populated preview.
/// Returns `[]` if `claimCount == 0` so the resulting match row stays
/// non-reviewable (drives the disabled-row state in the same preview).
///
/// Alternates claims between local and remote, weights the final tally
/// toward `localWins`, and uses a 12-card spread snapshot per claim with
/// the trio identified by index.
private func makePreviewClaimHistory(
    opponentName: String,
    localWins: Bool,
    claimCount: Int
) -> [VersusClaimEvent] {
    guard claimCount > 0 else { return [] }
    let board: [SetCard] = [
        SetCard(shape: .circle,   count: .one,   color: .red,   fill: .empty),
        SetCard(shape: .square,   count: .two,   color: .green, fill: .rightHalf),
        SetCard(shape: .triangle, count: .three, color: .blue,  fill: .filled),
        SetCard(shape: .circle,   count: .two,   color: .red,   fill: .rightHalf),
        SetCard(shape: .square,   count: .three, color: .green, fill: .filled),
        SetCard(shape: .triangle, count: .one,   color: .blue,  fill: .empty),
        SetCard(shape: .circle,   count: .three, color: .green, fill: .empty),
        SetCard(shape: .square,   count: .one,   color: .blue,  fill: .rightHalf),
        SetCard(shape: .triangle, count: .two,   color: .red,   fill: .filled),
        SetCard(shape: .circle,   count: .one,   color: .green, fill: .filled),
        SetCard(shape: .square,   count: .three, color: .blue,  fill: .rightHalf),
        SetCard(shape: .triangle, count: .two,   color: .blue,  fill: .empty)
    ]
    let trioIndexSets: [[Int]] = [
        [0, 1, 2], [3, 4, 5], [6, 7, 8], [9, 10, 11],
        [0, 4, 8], [1, 5, 9], [2, 6, 10], [3, 7, 11]
    ]
    var hostScore = 0, guestScore = 0, hostTrios = 0, guestTrios = 0
    return (0..<claimCount).map { i in
        // Lean slightly toward the local player in win cases, opponent in loss.
        let localClaims = localWins ? (i % 2 == 0) : (i % 3 != 0)
        let indices = trioIndexSets[i % trioIndexSets.count]
        let trio = indices.map { board[$0] }
        let points = Int.random(in: 1...4)
        if localClaims {
            hostScore += points
            hostTrios += 1
        } else {
            guestScore += points
            guestTrios += 1
        }
        return VersusClaimEvent(
            id: UUID(),
            claimer: localClaims ? "P-1" : "P-2",
            claimerDisplayName: localClaims ? "You" : opponentName,
            claimerIsLocal: localClaims,
            boardSnapshot: board,
            trio: trio,
            claimedAt: Date(timeIntervalSinceReferenceDate: TimeInterval(i * 20)),
            hostScoreAfter: hostScore,
            guestScoreAfter: guestScore,
            hostTriosAfter: hostTrios,
            guestTriosAfter: guestTrios
        )
    }
}
