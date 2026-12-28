import SwiftUI

struct DailyHeroCard: View {
    let record: DailyRecord?
    let streak: Int
    let onPlay: () -> Void
    let onArchive: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Daily Puzzle", systemImage: "calendar").font(.headline)
                Spacer()
                Button("Archive", systemImage: "clock", action: onArchive)
                    .font(.subheadline.bold())
                    .padding(.vertical, 8)
            }
            if let record {
                Text("^[\(record.score) point](inflect: true)").font(.title2.bold())
                if let trios = record.trios {
                    Text(["\(trios) \(trios == 1 ? "trio" : "trios")", record.assistance]
                        .compactMap { $0 }.joined(separator: " · "))
                        .font(.subheadline)
                }
                ShareLink(item: record.shareText(streak: streak)) {
                    Label("Share Result", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            } else {
                Text("Everyone plays the same deck today. Finish without hints for an unassisted result.")
                    .font(.subheadline)
                Button(action: onPlay) {
                    Text("Start Today").font(.headline).frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
        }
        .tint(.indigo)
        .padding(.horizontal, 16)
        .padding(.bottom, 14)
        .padding(.top, 6)
        .background(.indigo.opacity(0.1), in: .rect(cornerRadius: 20))
    }
}

struct PuzzleArchive: View {
    @Environment(DailyStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var replay: PuzzleDay?

    private struct PuzzleDay: Identifiable {
        let id: Date
    }

    private var days: [Date] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        return (1...30).compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(days, id: \.self) { day in
                        Button {
                            replay = PuzzleDay(id: day)
                        } label: {
                            HStack {
                                Text(day, format: .dateTime.month().day()).font(.headline)
                                Spacer()
                                if let record = store.pastRecords.last(where: { Calendar.current.isDate($0.day, inSameDayAs: day) }) {
                                    Text("\(record.score) pts").foregroundStyle(.secondary)
                                }
                                Image(systemName: "play.fill").foregroundStyle(.indigo)
                            }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text("Replay the past 30 days without changing your daily score or streak.")
                        .textCase(nil)
                }
            }
            .navigationTitle("Daily Archive")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "xmark") { dismiss() }
                }
            }
            .fullScreenCover(item: $replay) { day in
                GameView(mode: .daily, puzzleDate: day.id, onExit: { replay = nil })
            }
        }
    }
}
