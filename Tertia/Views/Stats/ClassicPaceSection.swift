//
//  ClassicPaceSection.swift
//  Tertia
//
//  How quickly the player finds trios in Classic, game by game.
//

import Charts
import SwiftUI

struct ClassicPaceSection: View {
    let viewModel: StatsViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeading(title: "Classic Pace", color: .blue, systemImage: "stopwatch")

            let history = viewModel.classicPaceHistory
            if history.isEmpty {
                StatsPrompt(text: "Finish a Classic game to see how fast you find trios.")
            } else {
                ChartCard {
                    VStack(alignment: .leading, spacing: 12) {
                        CardTitle(title: "Seconds per Trio", detail: "Lower is faster")
                        if let pace = viewModel.classicPace {
                            Text(summary(pace))
                                .font(.subheadline)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        chart(history)
                    }
                }
            }
        }
    }

    private func summary(_ pace: (seconds: Double, change: Double)) -> String {
        let seconds = pace.seconds.formatted(.number.precision(.fractionLength(1)))
        let delta = abs(pace.change).formatted(.percent.precision(.fractionLength(0)))
        let change = abs(pace.change) < 0.005
            ? "about the same as"
            : "\(delta) \(pace.change < 0 ? "faster" : "slower") than"
        return "Your last three games averaged \(seconds) seconds, \(change) the three before."
    }

    private func chart(_ history: [StatsViewModel.PacePoint]) -> some View {
        Chart(history) { point in
            LineMark(x: .value("Date", point.date), y: .value("Seconds", point.secondsPerTrio))
                .interpolationMethod(.monotone)
            PointMark(x: .value("Date", point.date), y: .value("Seconds", point.secondsPerTrio))
                .symbolSize(32)
        }
        .foregroundStyle(.blue)
        .chartYAxis { AxisMarks(position: .leading) }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                AxisGridLine()
                AxisValueLabel(format: .dateTime.month(.abbreviated).day())
            }
        }
        .frame(height: 180)
        // Larger axis labels would overlap.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Seconds per trio in Classic")
        .accessibilityValue(
            "\(history.count) games. Most recent: \((history.last?.secondsPerTrio ?? 0).formatted(.number.precision(.fractionLength(1)))) seconds."
        )
    }
}
