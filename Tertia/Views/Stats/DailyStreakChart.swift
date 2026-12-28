//
//  DailyStreakChart.swift
//  Tertia
//

import SwiftUI

enum DailyStreakRange: String, CaseIterable, Identifiable {
    case week
    case month

    var id: String { rawValue }
    var label: String { self == .week ? "Week" : "Month" }

    /// Oldest to newest, ending today. Month starts on the first day of a week
    /// so every column is one weekday.
    func days(endingAt today: Date, calendar: Calendar = .current) -> [Date] {
        let end = calendar.startOfDay(for: today)
        var count = 7
        if self == .month {
            let weekday = calendar.component(.weekday, from: end)
            count = 4 * 7 + (weekday - calendar.firstWeekday + 7) % 7 + 1
        }
        return (0..<count).reversed().compactMap {
            calendar.date(byAdding: .day, value: -$0, to: end)
        }
    }
}

/// Calendar of recent puzzles. Each played day shows its score, with a stronger
/// fill on days close to the player's best.
struct DailyStreakChart: View {
    let records: [DailyRecord]
    let today: Date

    /// Until the player picks one, wide layouts have room for the month.
    @State private var chosenRange: DailyStreakRange?
    @Environment(\.horizontalSizeClass) private var sizeClass
    @ScaledMetric(relativeTo: .subheadline) private var cellHeight = 38
    private let calendar = Calendar.current

    init(records: [DailyRecord], today: Date, initialRange: DailyStreakRange? = nil) {
        self.records = records
        self.today = today
        _chosenRange = State(initialValue: initialRange)
    }

    private var range: DailyStreakRange {
        chosenRange ?? (sizeClass == .regular ? .month : .week)
    }

    var body: some View {
        let days = range.days(endingAt: today)
        // Travelling across time zones can leave two records on one local day.
        let scores = Dictionary(
            records.map { (calendar.startOfDay(for: $0.day), $0.score) },
            uniquingKeysWith: max
        )
        let best = max(1, records.map(\.score).max() ?? 1)

        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                CardTitle(title: "Your Days", detail: "\(dateRange(days))")
                Spacer()
                Picker("Range", selection: Binding(get: { range }, set: { chosenRange = $0 })) {
                    ForEach(DailyStreakRange.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                .fixedSize()
            }
            // Not lazy: a lazy grid under-reports its height to the card.
            Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                GridRow {
                    ForEach(0..<7, id: \.self) { column in
                        Text(days[column].formatted(.dateTime.weekday(.narrow)))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .accessibilityHidden(true)
                    }
                }
                ForEach(Array(stride(from: 0, to: days.count, by: 7)), id: \.self) { start in
                    GridRow {
                        ForEach(days[start..<min(start + 7, days.count)], id: \.self) { day in
                            cell(day, score: scores[day], best: best)
                        }
                    }
                }
            }
            Text("Numbers are your scores. Stronger color means closer to your best.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func cell(_ day: Date, score: Int?, best: Int) -> some View {
        let strong = score.map { Double($0) >= Double(best) * 0.7 } ?? false
        return RoundedRectangle(cornerRadius: 8)
            .fill(score == nil ? Color.secondary.opacity(0.1) : Color.purple.opacity(strong ? 0.9 : 0.25))
            .frame(height: cellHeight)
            .overlay {
                if let score {
                    Text("\(score)")
                        .font(.subheadline.bold())
                        .monospacedDigit()
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                        .foregroundStyle(strong ? Color.white : Color.primary)
                        .padding(.horizontal, 2)
                }
            }
            .overlay {
                if calendar.isDate(day, inSameDayAs: today) {
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(Color.primary, lineWidth: 2)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(day.formatted(date: .complete, time: .omitted))
            .accessibilityValue(score.map { "Score \($0)" } ?? "Not played")
    }

    private func dateRange(_ days: [Date]) -> String {
        let style = Date.FormatStyle.dateTime.month(.abbreviated).day()
        return "\((days.first ?? today).formatted(style)) – \(today.formatted(style))"
    }
}

#Preview("Week") {
    DailyStreakChart(
        records: [DailyRecord(day: .now, score: 12), DailyRecord(day: .now.addingTimeInterval(-3 * 86_400), score: 5)],
        today: .now
    )
    .padding()
}

#Preview("Month") {
    DailyStreakChart(
        records: (0..<15).map { DailyRecord(day: .now.addingTimeInterval(Double($0) * -2 * 86_400), score: 3 + $0) },
        today: .now,
        initialRange: .month
    )
    .padding()
}
