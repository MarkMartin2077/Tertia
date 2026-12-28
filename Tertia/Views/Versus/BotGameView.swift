import SwiftUI

struct BotGameView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("localPassAndPlay") private var pass = false
    @AppStorage("localPace") private var pace = LocalMatch.Pace.steady
    @State private var match: LocalMatch?
    @State private var confirm = false

    var body: some View {
        NavigationStack {
            Group {
                if let match, match.phase != .finished {
                    LocalBoard(match: match, isCovered: confirm)
                } else {
                    setup
                }
            }
            .boardBackground()
            .navigationTitle(match == nil ? "Play Offline" : pass ? "Pass & Play" : "Computer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") {
                        if let match, match.phase != .finished { confirm = true }
                        else { dismiss() }
                    }
                }
            }
            .confirmationDialog("Leave this match?", isPresented: $confirm, titleVisibility: .visible) {
                Button("Leave Match", role: .destructive) { dismiss() }
            }
        }
    }

    private var setup: some View {
        Form {
            Section {
                VStack(spacing: 12) {
                    Image(systemName: match != nil ? "trophy.fill" : pass ? "person.2.fill" : "cpu")
                        .font(.largeTitle)
                        .foregroundStyle(.teal)
                        .accessibilityHidden(true)
                    Text(match?.outcome ?? "First to five")
                        .font(.title.bold())
                    if let match {
                        Text("\(match.names[0])  \(match.points[0])   •   \(match.points[1])  \(match.names[1])")
                            .font(.headline.monospacedDigit())
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical)
            }
            Section {
                Picker("Opponent", selection: $pass) {
                    Text("Computer").tag(false)
                    Text("Pass & Play").tag(true)
                }
                .pickerStyle(.segmented)
                if !pass {
                    Picker("Speed", selection: $pace) {
                        ForEach(LocalMatch.Pace.allCases, id: \.self) { item in
                            Text("\(item.rawValue) · \(item.seconds)s").tag(item)
                        }
                    }
                }
            } footer: {
                Text(pass
                     ? "Take turns on this device. Find one trio in 20 seconds. A miss ends your turn. First to five wins."
                     : "Find a trio before the computer claims one in \(pace.seconds) seconds. A miss costs a moment. First to five wins.")
            }
            Section {
                Button {
                    match = LocalMatch(pace: pass ? nil : pace)
                } label: {
                    Text(match == nil ? "Start Match" : "Rematch").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .listRowBackground(Color.clear)
            }
        }
    }
}

private struct LocalBoard: View {
    let match: LocalMatch
    let isCovered: Bool
    @Environment(FeedbackService.self) private var feedback
    @Environment(\.scenePhase) private var scenePhase

    private struct Step: Equatable {
        let phase: LocalMatch.Phase
        let paused: Bool
    }

    private var shouldPause: Bool { isCovered || scenePhase != .active }

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                ForEach(0..<2, id: \.self) { i in
                    Text("\(match.names[i])  \(match.points[i])")
                        .font(.headline.monospacedDigit())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background((i == 0 ? Color.teal : Color.indigo).opacity(0.15), in: .capsule)
                }
            }
            if match.phase == .handoff {
                Spacer()
                Text(match.message).foregroundStyle(.secondary)
                Text("Pass to \(match.names[match.active])")
                    .font(.title.bold())
                Button("Start Turn") { match.start() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                Spacer()
            } else if match.isPaused {
                // Hidden so a pause can't be used as extra thinking time.
                Spacer()
                Label("Paused", systemImage: "pause.fill").font(.title.bold())
                Spacer()
            } else {
                if match.phase == .reveal {
                    Text(match.message).font(.headline)
                } else {
                    TimelineView(.periodic(from: .now, by: 0.2)) { context in
                        let left = max(0, Int(ceil(match.deadline.timeIntervalSince(context.date))))
                        Text("\(match.pace == nil ? match.names[match.active] : "Computer claims in") · \(left)s")
                            .font(.headline.monospacedDigit())
                    }
                }
                grid
            }
        }
        .padding(.horizontal)
        .padding(.bottom)
        .task(id: Step(phase: match.phase, paused: match.isPaused)) {
            switch match.phase {
            case .searching:
                if shouldPause { match.pause() }
                guard !match.isPaused else { return }
                try? await Task.sleep(for: .seconds(max(0, match.deadline.timeIntervalSinceNow)))
                if !Task.isCancelled { match.expire() }
            case .reveal:
                if match.invalid { feedback.invalidSet() }
                else if !match.selection.isEmpty { feedback.validSet() }
                try? await Task.sleep(for: .milliseconds(match.invalid ? 650 : 1050))
                if !Task.isCancelled {
                    match.advance()
                }
            default: break
            }
        }
        .onChange(of: shouldPause) { _, pause in
            if pause { match.pause() } else { match.resume() }
        }
    }

    private var grid: some View {
        GeometryReader { proxy in
            let count = proxy.size.width > proxy.size.height ? 6 : 3
            let rows = (match.board.boardSlots.count + count - 1) / count
            let height = max(62, (proxy.size.height + 8) / CGFloat(max(1, rows)) - 8)
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: count), spacing: 8) {
                    ForEach(match.board.boardSlots) { card in
                        SetCardView(card: card, isSelected: match.selection.contains(card),
                                    isInvalid: match.invalid && match.selection.contains(card),
                                    selectionColor: .teal, selectionCount: match.selection.count) {
                            feedback.cardTap()
                            match.tap(card)
                        }
                        .frame(height: height)
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}
