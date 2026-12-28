import SwiftUI

struct TutorialMenu: View {
    let onStart: (TutorialController) -> Void
    let onExit: () -> Void
    @AppStorage(TutorialRun.key) private var saved = Data()
    @AppStorage("hasFinishedTutorial") private var graduated = false
    @AppStorage("tutorial.lastFirstTry") private var firstTry = -1
    @State private var confirmingRestart = false

    var body: some View {
        let run = TutorialRun.load(saved)
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 14) {
                        if firstTry >= 0 {
                            Label("Trio Scholar", systemImage: "trophy.fill")
                                .font(.headline)
                            Text("Last run · \(firstTry) of \(TutorialPuzzles.count) on the first try")
                        }
                        if let run {
                            Text("Puzzle \(run.index + 1) of \(TutorialPuzzles.count)")
                                .font(.headline)
                            Text(TutorialPuzzles.all[run.index].title)
                            ProgressView(value: Double(run.index + 1), total: Double(TutorialPuzzles.count))
                        } else if firstTry < 0 {
                            Text("Learn to spot trios in \(TutorialPuzzles.count) puzzles. Your progress saves as you play.")
                        }
                        Button {
                            onStart(TutorialController(resume: run))
                        } label: {
                            Text(run != nil ? "Resume Tutorial" : graduated ? "Play Again" : "Start Tutorial")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        if run != nil {
                            Button("Start Over") { confirmingRestart = true }
                                .buttonStyle(.borderless)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .confirmationDialog("Start the tutorial over?", isPresented: $confirmingRestart,
                                                    titleVisibility: .visible) {
                                    Button("Start Over", role: .destructive) {
                                        saved = Data()
                                        onStart(TutorialController())
                                    }
                                } message: {
                                    Text("You’ll go back to puzzle 1. Your badge and last score stay.")
                                }
                        }
                    }
                    .padding(.vertical, 6)
                }
                Section {
                    ForEach(TutorialPuzzles.all) { puzzle in
                        Button {
                            onStart(TutorialController(replay: puzzle.index - 1))
                        } label: {
                            HStack(spacing: 12) {
                                Text(puzzle.index.formatted())
                                    .font(.headline.monospacedDigit())
                                    .frame(minWidth: 24)
                                    .foregroundStyle(Color.secondary)
                                Text(puzzle.title)
                                    .foregroundStyle(Color.primary)
                                Spacer()
                                if graduated || puzzle.index <= (run?.index ?? 0) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .accessibilityLabel("Completed")
                                }
                            }
                            .padding(.vertical, 5)
                            .contentShape(.rect)
                        }
                        .accessibilityHint("Play this puzzle without changing tutorial progress")
                    }
                } header: {
                    Text("Single puzzles")
                } footer: {
                    Text("Single puzzles leave your saved tutorial and accuracy unchanged.")
                }
            }
            .navigationTitle("Tutorial")
            .boardBackground()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark", action: onExit)
                }
            }
        }
        .tint(.indigo)
    }
}
