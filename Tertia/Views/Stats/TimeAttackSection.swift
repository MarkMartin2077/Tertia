//
//  TimeAttackSection.swift
//  Tertia
//
//  Time Attack stats panel: best scores, trend chart, and top runs. Game Center button surfaces only when
//  authentication has succeeded.
//

import SwiftUI
import GameKit

struct TimeAttackSection: View {
    @Bindable var viewModel: StatsViewModel
    @AppStorage("timeAttackSeconds") private var duration = 300
    @Environment(GameCenterService.self) private var gameCenter

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                SectionHeading(title: "Time Attack", color: .orange, systemImage: "timer")
                if gameCenter.isAuthenticated && viewModel.timeAttackDuration == 300 {
                    Button {
                        GKAccessPoint.shared.trigger(state: .leaderboards) { }
                    } label: {
                        Label("Leaderboard", systemImage: "trophy.fill")
                            .labelStyle(.iconOnly)
                            .font(.title3)
                            .foregroundStyle(.orange)
                    }
                    .accessibilityLabel("Open Game Center leaderboard")
                }
            }

            RoundDurationPicker(seconds: $viewModel.timeAttackDuration)
                .onChange(of: duration, initial: true) { _, value in
                    viewModel.timeAttackDuration = value
                }

            if viewModel.hasTimeAttackHistory {
                Text("Best scores")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                TileRow {
                    StatTile(value: viewModel.timeAttackBest.map(String.init) ?? "—", label: "All time")
                    StatTile(value: viewModel.timeAttackBestThisWeek.map(String.init) ?? "—", label: "This week")
                    StatTile(value: viewModel.timeAttackBestToday.map(String.init) ?? "—", label: "Today")
                }
                CardPair {
                    ChartCard {
                        TimeAttackTrendChart(entries: viewModel.timeAttackEntries)
                    }
                    TopRunsSection(entries: viewModel.topTimeAttackEntries(5))
                }
            } else {
                StatsPrompt(text: "Finish a run at this length to see your scores.")
            }
        }
    }
}

private struct TopRunsSection: View {
    let entries: [HighScoreEntry]

    var body: some View {
        ChartCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Top Runs")
                    .font(.headline)
                VStack(spacing: 0) {
                    ForEach(entries.enumerated(), id: \.element.id) { index, entry in
                        if index > 0 { Divider() }
                        TopRunRow(rank: index + 1, entry: entry)
                    }
                }
            }
        }
    }
}

private struct TopRunRow: View {
    let rank: Int
    let entry: HighScoreEntry

    var body: some View {
        HStack(spacing: 12) {
            Text("\(rank)")
                .foregroundStyle(.secondary)
                .frame(minWidth: 16)
            Text("^[\(entry.score) point](inflect: true)")
                .fontWeight(.semibold)
            Spacer()
            Text(entry.date.statsDay)
                .foregroundStyle(.secondary)
        }
        .font(.subheadline)
        .monospacedDigit()
        .padding(.vertical, 9)
        .accessibilityElement(children: .combine)
    }
}
