//
//  VersusSection.swift
//  Tertia
//
//  Versus stats panel: record tiles and the recent-matches list.
//

import SwiftUI

struct VersusSection: View {
    let viewModel: StatsViewModel

    /// `nil` shows matches from every variant.
    @State private var recentFilter: VersusVariant? = nil

    private var hasCompetitiveHistory: Bool {
        viewModel.versusWins + viewModel.versusLosses + viewModel.versusDraws + viewModel.versusForfeits > 0
    }

    /// Less common outcomes, listed only once they've happened.
    private var otherResults: String {
        [
            (viewModel.versusDraws, "draw", "draws"),
            (viewModel.versusForfeits, "forfeit", "forfeits"),
            (viewModel.coopRunsCompleted, "co-op run", "co-op runs"),
            (viewModel.coopRunsAbandoned, "unfinished co-op run", "unfinished co-op runs")
        ]
        .filter { $0.0 > 0 }
        .map { "\($0.0) \($0.0 == 1 ? $0.1 : $0.2)" }
        .joined(separator: " · ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeading(title: "Versus", color: .teal, systemImage: "person.2.fill")

            if viewModel.hasVersusHistory {
                if hasCompetitiveHistory {
                    TileRow {
                        StatTile(value: "\(viewModel.versusWins)", label: "Wins")
                        StatTile(value: "\(viewModel.versusLosses)", label: "Losses")
                        StatTile(
                            value: viewModel.versusWinRate?.formatted(.percent.precision(.fractionLength(0))) ?? "—",
                            label: "Win rate"
                        )
                    }
                }
                if !otherResults.isEmpty {
                    Text(otherResults)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                VariantFilterPicker(selection: $recentFilter)

                RecentVersusMatchesList(matches: viewModel.recentVersusMatches(20, variant: recentFilter))
                    .id(recentFilter)
            } else {
                StatsPrompt(text: "Play a Versus match to see your record.")
            }
        }
    }
}

/// Segmented control above the recent-matches list. `All` is the default;
/// the variant-specific buckets only appear if the user has at least one
/// match recorded for that variant — keeps the picker from showing four
/// empty buckets on day one.
private struct VariantFilterPicker: View {
    @Binding var selection: VersusVariant?

    var body: some View {
        Picker("Filter", selection: $selection) {
            Text("All").tag(VersusVariant?.none)
            ForEach(VersusVariant.allCases, id: \.self) { variant in
                Text(variant.shortName).tag(VersusVariant?.some(variant))
            }
        }
        .pickerStyle(.segmented)
    }
}

private struct RecentVersusMatchesList: View {
    let matches: [VersusMatchRecord]

    /// Match the user tapped to review. Non-nil → history sheet is shown.
    /// Only set for matches with a non-empty `claimHistory`; older records
    /// and forfeit-on-launch matches have nothing to review.
    @State private var reviewingMatch: VersusMatchRecord?

    @State private var showsAll = false
    private let collapsedCount = 5

    var body: some View {
        ChartCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Recent Matches")
                    .font(.headline)
                if matches.isEmpty {
                    Text("No matches in this mode yet.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                VStack(spacing: 0) {
                    ForEach(matches.prefix(showsAll ? matches.count : collapsedCount).enumerated(), id: \.element.id) { index, match in
                        if index > 0 { Divider() }
                        VersusMatchRow(match: match) { reviewingMatch = match }
                    }
                }
                if matches.count > collapsedCount {
                    Button(showsAll ? "Show Fewer" : "Show More") {
                        withAnimation(.spring) { showsAll.toggle() }
                    }
                    .font(.subheadline.weight(.medium))
                    .frame(minHeight: 36)
                }
            }
        }
        .sheet(item: $reviewingMatch) { match in
            VersusMatchHistoryView(
                history: match.claimHistory,
                variant: match.variant,
                isHost: match.wasHost,
                remoteDisplayName: match.opponentDisplayName ?? "Opponent",
                onClose: { reviewingMatch = nil }
            )
        }
    }
}

private struct VersusMatchRow: View {
    let match: VersusMatchRecord
    let onReview: () -> Void

    private var opponentName: String {
        match.opponentDisplayName ?? "Opponent"
    }

    private var canReview: Bool { !match.claimHistory.isEmpty }

    var body: some View {
        // Only matches with a recorded history are buttons. A disabled button
        // would fade the result, which is worth reading either way.
        if canReview {
            Button(action: onReview) { row }
                .buttonStyle(.plain)
                .accessibilityHint("Reviews the match")
        } else {
            row
        }
    }

    private var row: some View {
        HStack(spacing: 12) {
            VersusOutcomeBadge(outcome: match.outcome)
            VStack(alignment: .leading, spacing: 2) {
                Text(opponentName)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text("\(outcomeText) · \(match.date.statsDay)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text("\(match.yourScore)–\(match.opponentScore)")
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .accessibilityLabel("Score \(match.yourScore) to \(match.opponentScore)")
            if canReview {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 10)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private var outcomeText: String {
        switch match.outcome {
        case .win: return "Win"
        case .loss: return "Loss"
        case .forfeit: return "Forfeit"
        case .draw: return "Draw"
        case .coopCompleted: return "Co-op"
        case .coopAbandoned: return "Co-op, unfinished"
        }
    }
}

private struct VersusOutcomeBadge: View {
    let outcome: VersusOutcome

    var body: some View {
        Text(letter)
            .font(.subheadline.bold())
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .frame(width: 30, height: 30)
            .background(tint.opacity(0.3), in: .circle)
            .accessibilityHidden(true)
    }

    private var letter: String {
        switch outcome {
        case .win: return "W"
        case .loss: return "L"
        case .forfeit: return "F"
        case .draw: return "D"
        case .coopCompleted: return "C"
        case .coopAbandoned: return "—"
        }
    }

    private var tint: Color {
        switch outcome {
        case .win: return .green
        case .loss: return .red
        case .forfeit: return .orange
        case .draw: return .gray
        case .coopCompleted: return .teal
        case .coopAbandoned: return .gray
        }
    }
}
