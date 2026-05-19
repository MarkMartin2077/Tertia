//
//  VersusGameOverSheet.swift
//  Tertia
//
//  End-of-match sheet for versus mode. Renders the outcome banner, both
//  players' detailed stats, and a rematch state machine driven by
//  VersusGame.rematchState.
//

import SwiftUI

struct VersusGameOverSheet: View {
    let game: VersusGame
    let onDone: () -> Void
    let onFindNewMatch: () -> Void

    @Environment(FeedbackService.self) private var feedback
    @Environment(VersusStore.self) private var versusStore

    @State private var showMatchHistory = false

    init(
        game: VersusGame,
        onDone: @escaping () -> Void,
        onFindNewMatch: @escaping () -> Void = {}
    ) {
        self.game = game
        self.onDone = onDone
        self.onFindNewMatch = onFindNewMatch
    }

    var body: some View {
        VStack(spacing: 24) {
            VStack(spacing: 8) {
                Text(headlineTitle)
                    .font(.largeTitle.bold())
                    .foregroundStyle(headlineTint)
                    .multilineTextAlignment(.center)
                Text(headlineSubtitle)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                if let h2h = headToHeadSummary {
                    Text(h2h)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.tertiary)
                        .monospacedDigit()
                        .accessibilityLabel("Series record: \(h2h)")
                }
            }

            HStack(spacing: 16) {
                PlayerStatColumn(
                    name: game.localDisplayName,
                    score: game.localScore,
                    trios: game.localTrios,
                    longestStreak: game.localLongestStreak,
                    fastestSetSeconds: game.localFastestSetSeconds,
                    tint: localColumnTint
                )
                PlayerStatColumn(
                    name: game.remoteDisplayName,
                    score: game.remoteScore,
                    trios: game.remoteTrios,
                    longestStreak: game.remoteLongestStreak,
                    fastestSetSeconds: game.remoteFastestSetSeconds,
                    tint: remoteColumnTint
                )
            }

            RematchActionArea(
                game: game,
                onDone: onDone,
                onFindNewMatch: onFindNewMatch
            )

            // Secondary review link — sits below the rematch CTAs so it
            // doesn't compete for attention. Only meaningful when the match
            // actually had successful claims to review.
            if !game.claimHistory.isEmpty {
                Button {
                    showMatchHistory = true
                } label: {
                    Label("Review match", systemImage: "rectangle.stack")
                        .font(.subheadline.weight(.medium))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .top) {
            // Confetti is purely celebratory — only render on a true win.
            // `.opponentForfeited` / `.opponentDisconnected` wins still get
            // confetti because the local player technically won.
            if game.outcome == .win {
                ConfettiView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .ignoresSafeArea()
            }
        }
        .accessibilityAddTraits(.isModal)
        .sheet(isPresented: $showMatchHistory) {
            VersusMatchHistoryView(game: game, onClose: { showMatchHistory = false })
        }
        .onAppear {
            playOutcomeFeedback()
        }
    }

    private var headlineTitle: String {
        switch game.outcome {
        case .win: return "You won!"
        case .loss: return "You lost"
        case .draw: return "Draw"
        case .forfeit: return "Match ended"
        case .coopCompleted: return "Run complete"
        case .coopAbandoned: return "Run abandoned"
        case .none: return "Match complete"
        }
    }

    private var headlineSubtitle: String {
        switch game.outcome {
        case .win:
            switch game.winSource {
            case .opponentForfeited:
                return "\(game.remoteDisplayName) forfeited."
            case .opponentDisconnected:
                return "\(game.remoteDisplayName) disconnected."
            case .scoreFinal, .none:
                return "Great race vs \(game.remoteDisplayName)."
            }
        case .loss:
            return "\(game.remoteDisplayName) edged you out."
        case .draw:
            return "Tied with \(game.remoteDisplayName)."
        case .forfeit:
            return "\(game.remoteDisplayName) takes the win."
        case .coopCompleted:
            return "Cleared the deck with \(game.remoteDisplayName)."
        case .coopAbandoned:
            return "\(game.remoteDisplayName) left the run."
        case .none:
            return ""
        }
    }

    /// "3-2 vs Alex" — pulled from VersusStore by opponent display name.
    /// Returns nil when this is the first match against this opponent (don't
    /// show "0-0" — feels weird as a hero stat).
    private var headToHeadSummary: String? {
        let h2h = versusStore.headToHead(against: game.remoteDisplayName)
        guard h2h.wins + h2h.losses > 0 else { return nil }
        return "\(h2h.wins)-\(h2h.losses) vs \(game.remoteDisplayName)"
    }

    /// Title color shifts with outcome — we want the screen to *feel*
    /// different on win vs loss vs forfeit, not just the words to differ.
    private var headlineTint: Color {
        switch game.outcome {
        case .win: return game.variant.accent
        case .loss: return .secondary
        case .draw: return .primary
        case .forfeit: return .secondary
        case .coopCompleted: return game.variant.accent
        case .coopAbandoned: return .secondary
        case .none: return .primary
        }
    }

    /// Local column wears the accent on win/draw; on loss/forfeit the accent
    /// shifts to the remote column so the visual energy points at whoever
    /// actually came out ahead. Coop runs share the accent across both
    /// columns since there's no winner.
    private var localColumnTint: Color {
        switch game.outcome {
        case .win, .draw: return game.variant.accent
        case .coopCompleted: return game.variant.accent
        case .loss, .forfeit, .coopAbandoned, .none: return .secondary
        }
    }

    private var remoteColumnTint: Color {
        switch game.outcome {
        case .loss, .forfeit: return game.variant.accent
        case .coopCompleted: return game.variant.accent
        case .win, .draw, .coopAbandoned, .none: return .secondary
        }
    }

    private func playOutcomeFeedback() {
        switch game.outcome {
        case .win: feedback.personalBest()
        case .loss, .forfeit: feedback.timerExpired()
        case .draw: feedback.timerWarning()
        case .coopCompleted: feedback.personalBest()
        case .coopAbandoned: feedback.timerExpired()
        case .none: break
        }
    }
}

// MARK: - Per-player stats

private struct PlayerStatColumn: View {
    let name: String
    let score: Int
    let trios: Int
    let longestStreak: Int
    let fastestSetSeconds: Double?
    let tint: Color

    var body: some View {
        VStack(spacing: 8) {
            Text(name)
                .font(.subheadline.bold())
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)

            Text("\(score)")
                .font(.system(size: 44, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(tint == .secondary ? .primary : tint)

            VStack(alignment: .leading, spacing: 4) {
                // Plain ternary pluralization — `String(localized:"^[…]")`
                // only resolves inflection when a String Catalog entry exists
                // in the bundle, which Tertia (English-only, no catalog)
                // doesn't have. The runtime would otherwise return the
                // literal markdown.
                StatLine(
                    icon: "checkmark.seal.fill",
                    color: .teal,
                    label: "\(trios) \(trios == 1 ? "trio" : "trios")"
                )
                if longestStreak >= 2 {
                    StatLine(
                        icon: "flame.fill",
                        color: .orange,
                        label: "×\(longestStreak) best streak"
                    )
                }
                if let seconds = fastestSetSeconds {
                    let formatted = seconds.formatted(.number.precision(.fractionLength(1)))
                    StatLine(
                        icon: "bolt.fill",
                        color: .yellow,
                        label: "\(formatted)s fastest"
                    )
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .padding(.horizontal, 12)
        .background(.background.secondary, in: .rect(cornerRadius: 16))
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color.secondary.opacity(0.2), lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
    }

    private var accessibilitySummary: String {
        var parts = ["\(name): \(score) points"]
        parts.append(String(localized: "^[\(trios) trio](inflect: true)"))
        if longestStreak >= 2 {
            parts.append("Longest streak \(longestStreak)")
        }
        if let seconds = fastestSetSeconds {
            parts.append("Fastest set \(seconds.formatted(.number.precision(.fractionLength(1)))) seconds")
        }
        return parts.joined(separator: ", ")
    }
}

private struct StatLine: View {
    let icon: String
    let color: Color
    /// Plain `String` — callers resolve any `^[…](inflect:)` markdown via
    /// `String(localized:)` before constructing the line. A `Text(verbatim:)`
    /// overload here is intentional: it sidesteps the LocalizedStringKey path
    /// that was silently breaking inflection inside the column.
    let label: String

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: icon)
                .foregroundStyle(color)
                .imageScale(.small)
                .frame(width: 14)
            Text(verbatim: label)
                .font(.caption.weight(.medium))
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Rematch state-driven action area

private struct RematchActionArea: View {
    let game: VersusGame
    let onDone: () -> Void
    let onFindNewMatch: () -> Void

    var body: some View {
        Group {
            // Once the session is dead, no rematch handshake can succeed —
            // skip the in-flight states (idle/localRequested/opponentRequested)
            // and show the "find a new match" path immediately. `.agreed`
            // is a brief transition state we leave alone; if the session
            // dies mid-rematch the new game will fail through its own path.
            if !game.isSessionConnected, game.rematchState != .agreed {
                ConnectionLostActions(
                    opponentName: game.remoteDisplayName,
                    accent: game.variant.accent,
                    onFindNewMatch: onFindNewMatch,
                    onDone: onDone
                )
            } else {
                switch game.rematchState {
                case .idle:
                    IdleActions(game: game, onDone: onDone)
                case .localRequested:
                    WaitingActions(game: game, onDone: onDone)
                case .opponentRequested:
                    OpponentReadyActions(game: game, onDone: onDone)
                case .agreed:
                    // Brief transition state — sheet will dismiss when outcome
                    // flips back to nil. Show a placeholder so the buttons don't
                    // flash an in-between layout.
                    ProgressView("Starting…")
                        .controlSize(.large)
                        .padding()
                case .opponentDeclined:
                    DeclinedActions(
                        opponentName: game.remoteDisplayName,
                        accent: game.variant.accent,
                        onFindNewMatch: onFindNewMatch,
                        onDone: onDone
                    )
                }
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: game.rematchState)
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: game.isSessionConnected)
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }
}

private struct ConnectionLostActions: View {
    let opponentName: String
    let accent: Color
    let onFindNewMatch: () -> Void
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "wifi.exclamationmark")
                Text("Connection to \(opponentName) lost.")
                    .font(.subheadline.weight(.medium))
            }
            .foregroundStyle(.orange)

            Button(action: onFindNewMatch) {
                Label("Find a new match", systemImage: "bolt.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(accent)

            Button(action: onDone) {
                Text("Done")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
    }
}

private struct IdleActions: View {
    let game: VersusGame
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Button {
                Task { await game.requestRematch() }
            } label: {
                Label("Rematch", systemImage: "arrow.clockwise")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(game.variant.accent)

            Button(action: {
                Task { await game.declineRematch() }
                onDone()
            }) {
                Text("Done")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
    }
}

private struct WaitingActions: View {
    let game: VersusGame
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                ProgressView()
                    .controlSize(.regular)
                Text("Waiting for \(game.remoteDisplayName)…")
                    .font(.subheadline.weight(.medium))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(.background.secondary, in: .rect(cornerRadius: 12))

            Button(action: {
                Task { await game.declineRematch() }
                onDone()
            }) {
                Text("Cancel and Leave")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
    }
}

private struct OpponentReadyActions: View {
    let game: VersusGame
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                Text("\(game.remoteDisplayName) is ready to go again.")
                    .font(.subheadline.weight(.medium))
            }
            .foregroundStyle(game.variant.accent)

            Button {
                Task { await game.requestRematch() }
            } label: {
                // Different verb than the idle "Rematch" so the relationship
                // between the message above and the action is unmistakable.
                Label("Accept Rematch", systemImage: "arrow.clockwise")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(game.variant.accent)

            Button(action: {
                Task { await game.declineRematch() }
                onDone()
            }) {
                Text("Done")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
    }
}

private struct DeclinedActions: View {
    let opponentName: String
    let accent: Color
    let onFindNewMatch: () -> Void
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Text("\(opponentName) left.")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)

            Button(action: onFindNewMatch) {
                Label("Find a new match", systemImage: "bolt.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(accent)

            Button(action: onDone) {
                Text("Done")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
    }
}
