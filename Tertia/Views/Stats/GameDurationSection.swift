//
//  GameDurationSection.swift
//  Tertia
//
//  Game-pace panel: a single chart card with the recent-sessions trend
//  and an average-overlay reference line.
//

import SwiftUI

struct GameDurationSection: View {
    let viewModel: StatsViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeading(title: "Game Pace", color: .blue, systemImage: "stopwatch")

            if let pace = viewModel.classicPace {
                let seconds = pace.seconds.formatted(.number.precision(.fractionLength(1)))
                let delta = abs(pace.change).formatted(.percent.precision(.fractionLength(0)))
                let change = abs(pace.change) < 0.005 ? "about the same as" : "\(delta) \(pace.change < 0 ? "faster" : "slower") than"
                Text("You averaged \(seconds)s per trio in your last three Classic games, \(change) the previous three.")
                    .font(.subheadline)
            }

            ChartCard {
                GameDurationTrendChart(
                    sessions: viewModel.recentGameDurationSessions(),
                    averageDurationSeconds: viewModel.averageGameDurationSeconds
                )
            }
        }
    }
}
