//
//  DailySection.swift
//  Tertia
//
//  Daily Puzzle stats panel: streak and best-score tiles, the day-by-day
//  calendar, and the score trend.
//

import SwiftUI

struct DailySection: View {
    let viewModel: StatsViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeading(title: "Daily Puzzle", color: .purple, systemImage: "calendar")

            if viewModel.hasDailyHistory {
                TileRow {
                    StatTile(value: "\(viewModel.currentStreak)", label: "Day streak")
                    StatTile(value: "\(viewModel.bestStreak)", label: "Best streak")
                    StatTile(value: viewModel.dailyBest.map(String.init) ?? "—", label: "Best score")
                }
                CardPair {
                    ChartCard {
                        DailyStreakChart(records: viewModel.dailyHistory, today: .now)
                    }
                    ChartCard {
                        DailyScoreTrendChart(records: viewModel.dailyHistory)
                    }
                }
            } else {
                StatsPrompt(text: "Complete today’s puzzle to start your streak.")
            }
        }
    }
}
