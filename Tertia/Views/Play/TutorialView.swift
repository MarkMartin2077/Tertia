import SwiftUI

struct TutorialView: View {
    let source: TutorialAnalytics.Source
    let onExit: (Bool, GameMode?) -> Void
    @State private var run: TutorialController?
    @Environment(TutorialAnalytics.self) private var analytics

    var body: some View {
        if let controller = run {
            if controller.finishedNaturally {
                TutorialCompletionSheet(firstTryCount: controller.firstTryCount, onPlayNormal: {
                    analytics.completionChoice(.playNormal)
                    onExit(true, .normal)
                }, onPractice: {
                    analytics.completionChoice(.practice)
                    onExit(true, .practice)
                }, onBackToMenu: {
                    analytics.completionChoice(.backToMenu)
                    onExit(true, nil)
                })
                .onAppear { analytics.tutorialCompleted() }
            } else {
                NavigationStack {
                    TutorialLesson(controller: controller)
                        .id(controller.currentIndex)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Lessons", systemImage: "list.number") {
                                    logExit(controller)
                                    run = nil
                                }
                            }
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("Close tutorial", systemImage: "xmark") {
                                    logExit(controller)
                                    onExit(false, nil)
                                }
                            }
                        }
                }
                .tint(.indigo)
                .onChange(of: controller.isComplete) { _, done in
                    if done && controller.isReplay { run = nil }
                }
            }
        } else {
            TutorialMenu(onStart: { session in
                run = session
                if !session.isReplay { analytics.tutorialStarted(source: source) }
            }, onExit: { onExit(false, nil) })
        }
    }

    private func logExit(_ controller: TutorialController) {
        guard !controller.isReplay else { return }
        analytics.tutorialSkipped(at: controller.currentIndex + 1)
    }
}

private struct TutorialLesson: View {
    let controller: TutorialController
    @Environment(FeedbackService.self) private var feedback
    @Environment(TutorialAnalytics.self) private var analytics
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hinted = false
    @State private var anchor: Set<UUID> = []
    @AccessibilityFocusState private var instructionFocused: Bool

    private var puzzle: TutorialPuzzle { controller.currentPuzzle }
    private var prediction: Bool { controller.isPrediction }
    private var building: Bool { prediction && controller.predictionStep < 4 }
    private var solution: [SetCard] {
        puzzle.solutionAttributes.compactMap { value in
            puzzle.cards.first { SetCardAttributes($0) == value }
        }
    }
    private var guided: Set<UUID> {
        if hinted { return anchor }
        return puzzle.index <= 3 ? Set(solution.map(\.id)) : []
    }

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Puzzle \(puzzle.index) of \(TutorialPuzzles.count)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                        ProgressView(value: Double(puzzle.index), total: Double(TutorialPuzzles.count))
                            .accessibilityHidden(true)
                    }
                    .id("top")
                    Text(puzzle.title)
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .accessibilityAddTraits(.isHeader)
                    if building {
                        PredictCardView(controller: controller, trio: solution)
                    } else {
                        Text(LocalizedStringKey(instruction))
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityFocused($instructionFocused)
                        board
                        if let verdict = controller.verdict {
                            TutorialVerdict(cards: controller.selectedCards, explanation: verdict,
                                            takeaway: takeaway(for: verdict),
                                            isFinal: controller.isCapstone || controller.isReplay,
                                            onContinue: { proceed(verdict) },
                                            onHint: controller.allowsHint ? { revealPair() } : nil)
                        } else if controller.needsDeal {
                            dealButton
                        } else if controller.allowsHint {
                            hintControls
                        }
                    }
                    Color.clear.frame(height: 1).id("bottom")
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .frame(maxWidth: 540)
                .frame(maxWidth: .infinity)
            }
            .onChange(of: controller.isVerdictShowing) { _, showing in
                guard !controller.isComplete else { return }
                withAnimation(reduceMotion ? nil : .spring(duration: 0.28)) {
                    scroll.scrollTo(showing ? "bottom" : "top", anchor: showing ? .bottom : .top)
                }
                if !showing { focusInstruction() }
            }
            .onChange(of: building) { _, _ in
                preparePrediction()
                scroll.scrollTo("top", anchor: .top)
                focusInstruction()
            }
            .onAppear {
                if !controller.isReplay { analytics.puzzleReached(puzzle.index) }
                if controller.usedHint {
                    hinted = true
                    anchor = Set(solution.prefix(2).map(\.id))
                }
                preparePrediction()
                if controller.isVerdictShowing { scroll.scrollTo("bottom", anchor: .bottom) }
                else { focusInstruction() }
            }
        }
        .boardBackground()
        .navigationBarTitleDisplayMode(.inline)
        .tint(.indigo)
    }

    private var instruction: String {
        if prediction {
            return "Your pair is selected. Find the one card you predicted, with **two empty blue triangles**."
        }
        if controller.needsDeal {
            return controller.wrongAttempts < 2
                ? "Not every board has a trio. Look for one here. If you’re sure there isn’t one, tap **Deal 3**."
                : "There’s no trio on this board. Tap **Deal 3** to add cards."
        }
        if hinted { return "Start with the two marked cards. Which third card completes the trio?" }
        return puzzle.hint ?? "Find one trio on this full board. Check all four attributes."
    }

    private var board: some View {
        let count = controller.visibleCards.count
        let columns = count == 4 ? 2 : count == 8 ? 4 : 3
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: columns), spacing: 10) {
            ForEach(controller.visibleCards) { card in
                let marked = guided.contains(card.id)
                let selected = controller.selectedIds.contains(card.id)
                SetCardView(card: card, isSelected: selected, isInvalid: false,
                            isHaloed: marked, selectionColor: .indigo,
                            selectionCount: controller.selectedCards.count) {
                    guard !controller.isVerdictShowing else { return }
                    if prediction && selected { return }
                    feedback.cardTap()
                    controller.select(card)
                    if let verdict = controller.verdict {
                        if verdict.isSet { feedback.validSet() }
                        else {
                            feedback.invalidSet()
                            analytics.puzzleWrong(puzzle.index, attemptNumber: controller.wrongAttempts)
                        }
                    }
                }
                .aspectRatio(count == 12 ? 1.18 : count == 4 ? 1.3 : 1, contentMode: .fit)
                .overlay {
                    if marked && !selected && !controller.isVerdictShowing {
                        RoundedRectangle(cornerRadius: 16)
                            .strokeBorder(.indigo, style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
                            .allowsHitTesting(false)
                    }
                }
                .accessibilityIdentifier("tutorial-card-\(puzzle.cards.firstIndex(of: card) ?? 0)")
            }
        }
    }

    private var dealButton: some View {
        Button {
            feedback.cardTap()
            withAnimation(reduceMotion ? nil : .spring(duration: 0.35)) { controller.dealThree() }
            focusInstruction()
        } label: {
            Label("Deal 3", systemImage: "plus").frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .accessibilityHint("Adds three cards to the board")
    }

    /// What this trio would mean in Classic, for the lessons on scoring,
    /// combos and dealing.
    private func takeaway(for verdict: SetExplanation) -> String? {
        guard verdict.isSet else { return nil }
        let points = verdict.difficultyPoints
        switch puzzle.index {
        case 8:
            let earned = verdict.analyses.filter { $0.outcome == .allDifferent }.map(\.attribute.label)
            return "In Classic, you score 1 point for each attribute that’s all different. This trio earns **\(points) points**, for \(earned.formatted(.list(type: .and)))."
        case 9:
            return "This trio earns **\(points) points**. Find it within 5 seconds of your last one and it earns **\(points * 2)**. Keep the streak going and it earns **\(points * 3)**. A miss ends the combo."
        case 11:
            return "In Classic, **Deal 3** works when the board has no trio and the deck still has cards."
        default:
            return nil
        }
    }

    @ViewBuilder private var hintControls: some View {
        if !hinted && puzzle.index > 3 {
            Button("Give Me a Hint", systemImage: "lightbulb", action: revealPair)
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity)
        } else {
            Text("\(controller.selectedCards.count) of 3 selected")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
        }
    }

    private func preparePrediction() {
        guard prediction, !building, controller.selectedCards.isEmpty else { return }
        for card in solution.prefix(2) { controller.select(card) }
    }

    private func proceed(_ verdict: SetExplanation) {
        controller.dismissVerdict()
        if !verdict.isSet {
            preparePrediction()
            if controller.needsAutomaticHint { revealPair() }
        }
    }

    private func revealPair() {
        if controller.isVerdictShowing { controller.dismissVerdict() }
        for card in controller.selectedCards { controller.select(card) }
        controller.markHintUsed()
        anchor = Set(solution.prefix(2).map(\.id))
        hinted = true
        feedback.hintTap()
        focusInstruction()
    }

    /// VoiceOver loses its place when a button is replaced. Wait for the new
    /// content to join the accessibility tree before moving focus to it.
    private func focusInstruction() {
        Task {
            try? await Task.sleep(for: .milliseconds(400))
            instructionFocused = true
        }
    }
}
