import SwiftUI

struct ModeSelectView: View {
    @Environment(DailyStore.self) private var dailyStore
    @Environment(VersusStore.self) private var versusStore
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage("timeAttackSeconds") private var seconds = 300
    @State private var showArchive = false
    @State private var showBots = false
    @State private var showChallenge = false
    @State private var showDuration = false

    let lastPlayed: GameMode?
    /// Changing this closes anything this screen has open.
    var closeRequest = 0
    let onSelect: (GameMode) -> Void
    let onVersus: () -> Void

    private var favorite: GameMode {
        switch lastPlayed {
        case .timeAttack: .timeAttack
        case .practice: .practice
        default: .normal
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                DailyHeroCard(record: dailyStore.todaysRecord, streak: dailyStore.displayedStreak,
                              onPlay: { onSelect(.daily) }, onArchive: { showArchive = true })
                Text("Quick Play").font(.title2.bold())
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12),
                                         count: typeSize.isAccessibilitySize ? 1 : 2), spacing: 12) {
                    ForEach([GameMode.normal, .timeAttack, .practice, .tutorial]) { mode in
                        Button {
                            if mode == .timeAttack { showDuration = true }
                            else { onSelect(mode) }
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Image(systemName: mode.systemImageName)
                                    .font(.title2)
                                    .frame(height: 28)
                                    .foregroundStyle(mode == .normal ? Color.indigo : mode.accentColor)
                                Text(mode.title).font(.headline)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .background(.background, in: .rect(cornerRadius: 18))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(mode.title)
                        .accessibilityHint(mode.description)
                    }
                }
                Text("Play Together").font(.title2.bold())
                VersusHeroCard(wins: versusStore.winCount, losses: versusStore.lossCount,
                               onChooseMode: onVersus, onLocal: { showBots = true },
                               onChallenge: { showChallenge = true })
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .frame(maxWidth: 620)
            .frame(maxWidth: .infinity)
        }
        .boardBackground()
        .onChange(of: closeRequest) {
            showArchive = false
            showBots = false
            showChallenge = false
            showDuration = false
        }
        .sheet(isPresented: $showArchive) { PuzzleArchive() }
        .fullScreenCover(isPresented: $showBots) { BotGameView() }
        .fullScreenCover(isPresented: $showChallenge) { ChallengeView() }
        .confirmationDialog("Choose a Time Attack round", isPresented: $showDuration, titleVisibility: .visible) {
            ForEach(RoundDurationPicker.choices, id: \.self) { duration in
                Button("^[\(duration / 60) minute](inflect: true)") {
                    seconds = duration
                    onSelect(.timeAttack)
                }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Tertia").font(.system(.largeTitle, design: .rounded, weight: .bold))
                HStack(spacing: 4) {
                    Image(systemName: "circle.fill").foregroundStyle(.red)
                    Image(systemName: "square.fill").foregroundStyle(.green)
                    Image(systemName: "triangle.fill").foregroundStyle(.blue)
                }
                .font(.caption)
                .accessibilityHidden(true)
                Spacer()
                if dailyStore.displayedStreak > 0 {
                    Label("\(dailyStore.displayedStreak)", systemImage: "flame.fill")
                        .font(.headline)
                        .accessibilityLabel("\(dailyStore.displayedStreak) day streak")
                }
            }
            Button { onSelect(favorite) } label: {
                Label(favorite == .timeAttack ? "Time Attack · \(seconds / 60) min" : "Play \(favorite.title)",
                      systemImage: "play.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(.indigo)
        }
    }
}

struct RoundDurationPicker: View {
    static let choices = [60, 180, 300]
    @Binding var seconds: Int

    var body: some View {
        Picker("Round length", selection: $seconds) {
            ForEach(Self.choices, id: \.self) { value in
                Text("\(value / 60) min").tag(value)
            }
        }
        .pickerStyle(.segmented)
    }
}
