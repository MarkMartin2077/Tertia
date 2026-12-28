//
//  GameView.swift
//  Tertia
//
//  Created by Mark Martin on 4/28/26.
//

import SwiftUI

struct GameView: View {
    @AppStorage("classicCoaching") private var classicCoaching = true
    @AppStorage("automaticDeals") private var automaticDeals = false

    let mode: GameMode
    let duration: Int
    let seed: UInt64?
    let onComplete: ((SetGame) -> Void)?
    let onExit: () -> Void

    @State private var game: SetGame
    @State private var controller: TimeAttackController?

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(HighScoreStore.self) private var highScoreStore
    @Environment(DailyStore.self) private var dailyStore
    @Environment(GameSessionStore.self) private var sessionStore
    @Environment(FeedbackService.self) private var feedback
    @Environment(MusicService.self) private var music
    @Environment(GameCenterService.self) private var gameCenter

    @State private var showNewGameConfirm = false
    @State private var showNoHintAlert = false
    @State private var showGameOver = false
    @State private var showExitConfirm = false
    @State private var showAudioSheet = false
    @State private var wasNewBest = false
    /// Captured at timer expiry for Time Attack runs that ended with zero
    /// trios found, so the game-over sheet can offer a "see what you
    /// missed" disclosure. Reset to nil at every new-game.
    @State private var missedTrioAtExpiry: [SetCard]? = nil
    @State private var taskTrigger = 0
    @State private var pulseToken = 0
    @State private var hasDealtInitialBoard = false
    @State private var dealOverlayPulse = false
    @State private var didFireTimerWarning = false

    /// Time Attack start-of-round countdown. `nil` when no countdown is
    /// running; otherwise holds the current "3 / 2 / 1" value.
    @State private var countdownValue: Int? = nil

    // Practice slow-glow hint
    @State private var lastInteractionTime: Date = .now
    @State private var hintedCards: Set<SetCard> = []
    @State private var haloPulseToken: Int = 0

    // Time bonus toast
    @State private var bonusToastSeconds: Int? = nil
    @State private var bonusToastID: Int = 0

    // Points toast — fires on every scoring trio, anchored right of the score chip.
    @State private var pointsToastValue: Int? = nil
    @State private var pointsToastID: Int = 0

    /// Seconds of inactivity before the practice halo offers a hint.
    private let practiceHintDelay: TimeInterval = 25

    /// Calendar day the active daily puzzle was generated for. Used to guard
    /// against day-rollover crediting (user opens before midnight, completes
    /// after — the puzzle is still yesterday's, so the completion shouldn't
    /// be recorded as today's).
    @State private var puzzleDate: Date

    let columnCount = 3
    let cardSpacing = 6.0
    var columns: [GridItem] {
        Array(
            repeating: GridItem(.flexible(), spacing: cardSpacing),
            count: columnCount
        )
    }

    init(mode: GameMode = .normal,
         duration: Int = 300,
         puzzleDate: Date = .now,
         seed: UInt64? = nil,
         onComplete: ((SetGame) -> Void)? = nil,
         onExit: @escaping () -> Void = {}) {
        self.mode = mode
        self.onExit = onExit

        self.duration = duration
        self._puzzleDate = State(initialValue: puzzleDate)
        self.seed = seed
        self.onComplete = onComplete

        let deckBuilder: () -> [SetCard]
        if mode == .daily {
            deckBuilder = { DailyPuzzle.deck(for: puzzleDate) }
        } else if let seed {
            deckBuilder = { SetGame.seededStandardDeck(seed: seed) }
        } else {
            deckBuilder = SetGame.standardDeck
        }

        self._game = State(initialValue: SetGame(mode: mode, autoDeal: false, deckBuilder: deckBuilder))
        self._controller = State(initialValue: mode.usesTimer ? TimeAttackController(totalDuration: Double(duration)) : nil)
    }

    private var canPlay: Bool {
        scenePhase == .active && hasDealtInitialBoard && game.gameEndedAt == nil
            && (controller?.acceptsInput ?? true) && !shouldShowPracticeVerdict
    }

    private var shouldShowPracticeVerdict: Bool {
        mode == .practice && game.selectedCards.count == SetGame.setSize
    }

    private var shouldShowDealThreeOverlay: Bool {
        !mode.usesTimer && !automaticDeals && hasDealtInitialBoard
            && !game.hasSetOnBoard
            && !game.isGameOver
            && game.selectedCards.isEmpty
            && game.canDealThree
    }

    private var currentFailingAttributes: Set<CardAttribute> {
        guard mode == .practice, game.hasInvalidSelection else { return [] }
        return Set(explain(Array(game.selectedCards)).failingAttributes)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                VStack(spacing: 0) {
                    headerRow
                    gridArea
                        .disabled(!canPlay)
                        .overlay {
                            if shouldShowDealThreeOverlay {
                                dealThreeOverlay
                                    .transition(.scale(scale: 0.85).combined(with: .opacity))
                            }
                        }
                        .animation(.spring(response: 0.45, dampingFraction: 0.78), value: shouldShowDealThreeOverlay)
                }

                // Practice verdict overlays the bottom of the board rather
                // than pushing the grid via `safeAreaInset`. The visual
                // matrix verdict is ~3x taller than the old bar — a safe
                // area inset would shrink the cards into unreadable scraps.
                if shouldShowPracticeVerdict {
                    let selected = Array(game.selectedCards)
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        VerdictCard(
                            cards: selected,
                            explanation: explain(selected),
                            accentColor: mode.accentColor,
                            onDismiss: {
                                withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                                    game.acknowledgeSelection()
                                }
                            }
                        )
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .overlay {
                CountdownOverlay(value: countdownValue)
                    .allowsHitTesting(false)
            }
            .boardBackground()
            .opacity(showGameOver ? 0.5 : 1.0)
            .blur(radius: showGameOver ? 2 : 0)
            .animation(.default, value: showGameOver)
            .tint(mode.accentColor)
            .animation(.spring(response: 0.4, dampingFraction: 0.85), value: shouldShowPracticeVerdict)
            .toolbar { toolbarContent }
            .alert("No trios on the board", isPresented: $showNoHintAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Tap Deal 3 to add more cards.")
            }
            .confirmationDialog(
                "Start a new game?",
                isPresented: $showNewGameConfirm,
                titleVisibility: .visible
            ) {
                Button("New Game", role: .destructive) {
                    startNewGame()
                }
                Button("Cancel", role: .cancel) {}
            }
            .confirmationDialog(
                "Leave this game?",
                isPresented: $showExitConfirm,
                titleVisibility: .visible
            ) {
                Button("Leave", role: .destructive) {
                    exitGame()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Your current score will be lost.")
            }
            .onChange(of: game.isGameOver) { _, isOver in
                if isOver { finishRound() }
            }
            .task(id: game.lastSetAt) {
                guard let last = game.lastSetAt else { return }
                let deadline = last.addingTimeInterval(game.comboWindow)
                while !Task.isCancelled, game.lastSetAt == last {
                    let delay = deadline.timeIntervalSinceNow
                    guard delay > 0 else {
                        game.expireCombo()
                        return
                    }
                    do { try await Task.sleep(for: .seconds(delay)) }
                    catch { return }
                }
            }
            .onChange(of: game.score) { oldValue, newValue in
                guard newValue > oldValue else { return }
                if automaticDeals && !mode.usesTimer { game.dealUntilPlayable() }
                feedback.validSet()
                pointsToastValue = newValue - oldValue
                pointsToastID += 1
            }
            .onChange(of: game.boardSlots) { _, _ in
                // The board changed (Deal 3, refill, etc.) — clear any stale halo.
                if !hintedCards.isEmpty { hintedCards = [] }
            }
            .onChange(of: game.hasInvalidSelection) { _, isInvalid in
                if isInvalid {
                    feedback.invalidSet()
                    if mode == .practice { pulseToken += 1 }
                }
            }
            .onChange(of: scenePhase) { _, phase in
                handleScenePhase(phase)
                switch phase {
                case .active:     music.resume()
                case .background: music.suspend()
                case .inactive:   music.suspend()
                @unknown default: break
                }
            }
            .onAppear { music.gameStarted() }
            .onDisappear { music.gameStopped() }
            .task(id: taskTrigger) {
                guard scenePhase == .active, game.gameEndedAt == nil else { return }
                if !hasDealtInitialBoard {
                    await runDealAnimation()
                    guard !Task.isCancelled, game.boardSlots.count >= SetGame.boardSize else { return }
                    hasDealtInitialBoard = true
                    if mode.usesTimer || automaticDeals { game.dealUntilPlayable() }
                    if !mode.usesTimer { game.startPlaying() }
                }
                if let controller {
                    if !controller.hasStarted {
                        await runStartCountdown()
                        guard !Task.isCancelled, scenePhase == .active else { return }
                        game.startPlaying()
                        controller.start()
                    }
                    await runTimerWatcher()
                } else {
                    await runHintWatcher()
                }
            }
            .sheet(isPresented: $showGameOver) {
                gameOverSheet
                    // Non-dismissable. Swiping the sheet away used to
                    // expose a still-tappable board, letting the player
                    // claim more trios after time expired. Combined with
                    // SetGame's `gameEndedAt` guard, taps post-expiry
                    // are now a no-op either way.
                    .interactiveDismissDisabled()
            }
            .sheet(isPresented: $showAudioSheet) {
                InGameAudioSheet(onDone: { showAudioSheet = false })
            }
        }
    }

    // MARK: - Subviews

    private var headerRow: some View {
        HStack(alignment: .firstTextBaseline) {
            scoreChip
                .overlay(alignment: .trailing) {
                    PointsToast(value: $pointsToastValue, id: pointsToastID)
                        .alignmentGuide(.trailing) { d in d[.leading] - 8 }
                }
            Spacer()

            if mode.usesTimer, let controller {
                TimerLabel(controller: controller)
                    .overlay(alignment: .leading) {
                        // Anchor toast just to the left of the timer — its
                        // trailing edge sits 8pt before the timer's leading.
                        bonusToast
                            .alignmentGuide(.leading) { d in d[.trailing] + 8 }
                    }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 6)
        .padding(.bottom, 10)
    }

    private var scoreChip: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text("Score: \(game.score)")
                    .font(.title.bold())
                    .monospacedDigit()
                    .contentTransition(.numericText())
                if let last = game.lastSetAt {
                    TimelineView(.periodic(from: last, by: 0.1)) { context in
                        let remaining = max(0, 1 - context.date.timeIntervalSince(last) / game.comboWindow)
                        Text("×\(game.multiplier)")
                            .font(.caption.bold())
                            .frame(width: 34, height: 34)
                            .background(.orange.opacity(0.15), in: Circle())
                            .overlay {
                                Circle().trim(from: 0, to: remaining)
                                    .stroke(.orange, lineWidth: 3)
                                    .rotationEffect(.degrees(-90))
                            }
                            .accessibilityLabel("Combo multiplier ×\(game.multiplier)")
                    }
                }
            }
            HStack(spacing: 10) {
                Text("^[\(game.totalSetsFound) trio](inflect: true)")
                Label("\(game.deck.count)", systemImage: "rectangle.stack")
                    .accessibilityLabel("\(game.deck.count) cards remaining")
                if game.hintsUsed > 0 {
                    Text("Assisted")
                }
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .overlay(alignment: .bottomLeading) {
            if classicCoaching, mode == .normal, game.hasInvalidSelection,
               let failed = explain(Array(game.selectedCards)).failingAttributes.first {
                Text("\(failed.label.capitalized) must match or all differ")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.red)
                    .fixedSize()
                    .padding(.horizontal, 4)
                    .background(.regularMaterial, in: Capsule())
            }
        }
    }

    @ViewBuilder
    private var bonusToast: some View {
        if let seconds = bonusToastSeconds {
            Text("+\(seconds)s")
                .font(.headline.bold())
                .foregroundStyle(.orange)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Color.orange.opacity(0.18), in: .capsule)
                .id(bonusToastID)
                .transition(reduceMotion
                    ? .opacity
                    : .move(edge: .trailing).combined(with: .opacity))
                .accessibilityLabel("Plus \(seconds) seconds bonus")
                .task(id: bonusToastID) {
                    try? await Task.sleep(for: .milliseconds(900))
                    withAnimation(.easeOut(duration: 0.3)) {
                        bonusToastSeconds = nil
                    }
                }
        }
    }

    private var dealThreeOverlay: some View {
        Button {
            feedback.dealDeck()
            game.dealThreeMore()
        } label: {
            HStack(spacing: 16) {
                fannedCardsIcon
                VStack(alignment: .leading, spacing: 2) {
                    Text("DEAL 3")
                        .font(.title2.weight(.heavy))
                        .tracking(2)
                    Text("No trio on this board")
                        .font(.caption.weight(.medium))
                        .opacity(0.8)
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 22)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 18)
                    .fill(mode.accentColor.gradient)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 18)
                    .strokeBorder(.white.opacity(0.22), lineWidth: 1)
            }
            .shadow(color: mode.accentColor.opacity(0.35), radius: 14, y: 6)
            .scaleEffect(dealOverlayPulse ? 1.04 : 1.0)
            .animation(
                reduceMotion
                    ? nil
                    : .easeInOut(duration: 1.1).repeatCount(3, autoreverses: true),
                value: dealOverlayPulse
            )
        }
        .buttonStyle(.plain)
        .onAppear {
            guard !reduceMotion else { return }
            dealOverlayPulse = true
        }
        .onDisappear { dealOverlayPulse = false }
        .accessibilityLabel("Deal three more cards")
        .accessibilityHint("No trio is on the board. Tap to add three more cards.")
    }

    private var fannedCardsIcon: some View {
        ZStack {
            miniCard(symbol: "circle.fill", tint: .red)
                .rotationEffect(.degrees(-14))
                .offset(x: -16, y: 4)
            miniCard(symbol: "square.fill", tint: .green)
                .offset(x: 0, y: -2)
            miniCard(symbol: "triangle.fill", tint: .blue)
                .rotationEffect(.degrees(14))
                .offset(x: 16, y: 4)
        }
        .frame(width: 72, height: 56)
    }

    private func miniCard(symbol: String, tint: Color) -> some View {
        RoundedRectangle(cornerRadius: 5)
            .fill(.white)
            .frame(width: 30, height: 42)
            .overlay {
                RoundedRectangle(cornerRadius: 5)
                    .strokeBorder(.black.opacity(0.12), lineWidth: 0.5)
            }
            .overlay {
                Image(systemName: symbol)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(tint)
            }
            .shadow(color: .black.opacity(0.25), radius: 3, y: 2)
    }

    private var gridArea: some View {
        GeometryReader { geometry in
            // Floor at boardSize/columnCount so cells don't resize during the
            // deal animation (when boardSlots.count < boardSize).
            let baseRows = SetGame.boardSize / columnCount
            let actualRows = Int(ceil(Double(game.boardSlots.count) / Double(columnCount)))
            let rows = max(baseRows, actualRows)
            let totalSpacing = CGFloat(rows - 1) * cardSpacing
            let cellHeight = max(0, (geometry.size.height - totalSpacing) / CGFloat(rows))

            LazyVGrid(columns: columns, spacing: cardSpacing) {
                ForEach(game.boardSlots) { card in
                    let inInvalidTrio = game.hasInvalidSelection && game.selectedCards.contains(card)
                    SetCardView(
                        card: card,
                        isSelected: game.selectedCards.contains(card),
                        isInvalid: inInvalidTrio,
                        pulsingAttributes: inInvalidTrio ? currentFailingAttributes : [],
                        pulseToken: pulseToken,
                        isHaloed: hintedCards.contains(card),
                        haloPulseToken: haloPulseToken,
                        selectionColor: mode.accentColor,
                        selectionCount: game.selectedCards.count
                    ) {
                        guard canPlay else { return }
                        feedback.cardTap()
                        lastInteractionTime = .now
                        if !hintedCards.isEmpty { hintedCards = [] }
                        choose(card)
                    }
                    .frame(height: cellHeight)
                    .transition(.asymmetric(
                        insertion: .move(edge: .top).combined(with: .opacity),
                        removal: .scale.combined(with: .opacity)
                    ))
                }
            }
            .padding(.horizontal, 20)
        }
        .padding(.bottom, 24)
        .overlay { boardEdgeGlow.allowsHitTesting(false) }
    }

    private func choose(_ card: SetCard) {
        let priorScore = game.score
        game.select(card)
        if game.hasInvalidSelection, seed == nil, mode != .daily || Calendar.current.isDateInToday(puzzleDate) {
            Mastery.missed(explain(Array(game.selectedCards)).failingAttributes)
        }
        if game.score > priorScore, let controller {
            let added = controller.addTime(controller.perSetBonus)
            if added > 0 {
                bonusToastSeconds = Int(added)
                bonusToastID += 1
            }
            game.dealUntilPlayable()
        }
    }

    private var boardEdgeGlow: some View {
        let active = game.multiplier >= 2
        return RoundedRectangle(cornerRadius: 24)
            .strokeBorder(Color.orange.opacity(active ? 0.35 : 0), lineWidth: 3)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .blur(radius: 4)
            .animation(.easeInOut(duration: 0.4), value: game.multiplier)
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button("Modes", systemImage: "chevron.backward") {
                if game.score > 0 && !game.isGameOver {
                    showExitConfirm = true
                } else {
                    exitGame()
                }
            }
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            if mode != .daily {
                Button("New Game", systemImage: "arrow.clockwise") {
                    if game.score > 0 && !game.isGameOver {
                        showNewGameConfirm = true
                    } else {
                        startNewGame()
                    }
                }
                .disabled(countdownValue != nil)
            }
            if mode.allowsHint && seed == nil {
                Button("Hint", systemImage: "lightbulb") {
                    feedback.hintTap()
                    if !game.showHint() {
                        showNoHintAlert = true
                    }
                }
                .disabled(!canPlay)
            }
            Button("Sound", systemImage: "speaker.wave.2") {
                showAudioSheet = true
            }
            .accessibilityLabel("Sound and haptics")
        }
    }

    /// Stranded count is meaningful only for natural game-over (deck empty,
    /// no trio remaining). Timer-driven endings leave plenty of cards on the
    /// board but they aren't "stranded" in the cap-set sense, so suppress.
    private var strandedCardCount: Int? {
        game.isGameOver ? game.boardSlots.count : nil
    }

    @ViewBuilder
    private var gameOverSheet: some View {
        if mode == .daily {
            DailyGameOverSheet(
                date: puzzleDate,
                score: game.score,
                rewards: rewards,
                streak: Calendar.current.isDateInToday(puzzleDate) ? dailyStore.displayedStreak : 0,
                hints: game.hintsUsed,
                mistakes: game.mistakes,
                fastestSetSeconds: game.fastestSetSeconds,
                longestStreak: game.longestStreak >= 2 ? game.longestStreak : nil,
                strandedCardCount: strandedCardCount,
                totalTriosFound: game.totalSetsFound,
                gameDurationSeconds: game.gameDurationSeconds,
                averageTimeBetweenSetsSeconds: game.averageTimeBetweenSetsSeconds,
                onChangeMode: {
                    showGameOver = false
                    onExit()
                }
            )
            .presentationDetents([.large])
        } else {
            GameOverSheet(
                mode: mode,
                score: game.score,
                rewards: rewards,
                bestScore: seed == nil ? highScoreStore.bestScore(forDuration: Int(controller?.totalDuration ?? 0)) : nil,
                isNewBest: wasNewBest,
                fastestSetSeconds: game.fastestSetSeconds,
                longestStreak: game.longestStreak >= 2 ? game.longestStreak : nil,
                strandedCardCount: strandedCardCount,
                totalTriosFound: game.totalSetsFound,
                gameDurationSeconds: game.gameDurationSeconds,
                averageTimeBetweenSetsSeconds: game.averageTimeBetweenSetsSeconds,
                missedTrio: missedTrioAtExpiry,
                challenge: seed.map { FriendChallenge(seed: $0, target: game.score) },
                onPlayAgain: {
                    showGameOver = false
                    startNewGame()
                },
                onChangeMode: {
                    showGameOver = false
                    onExit()
                }
            )
            .presentationDetents([.large])
        }
    }

    // MARK: - Actions

    /// Cleans up transient overlay state before letting the parent dismiss
    /// us. Without this, the running countdown can collide with the parent's
    /// transition animation and freeze the screen.
    private func exitGame() {
        cancelCountdown()
        onExit()
    }

    private func startNewGame() {
        // Tear down the countdown overlay BEFORE incrementing taskTrigger so
        // the old task's animations don't overlap with the new deal animation.
        cancelCountdown()
        rewards = []
        game.clearBoard()
        if mode.usesTimer {
            controller = TimeAttackController(totalDuration: Double(duration))
        }
        wasNewBest = false
        hasDealtInitialBoard = false
        didFireTimerWarning = false
        missedTrioAtExpiry = nil
        taskTrigger += 1
    }

    private func runDealAnimation() async {
        let needed = min(
            SetGame.boardSize - game.boardSlots.count,
            game.deck.count
        )
        guard needed > 0 else { return }

        feedback.dealDeck()
        let dealInterval: Duration = .milliseconds(40)
        for _ in 0..<needed {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                _ = game.dealOne()
            }
            do {
                try await Task.sleep(for: dealInterval)
            } catch {
                return
            }
        }
    }

    private func handleScenePhase(_ phase: ScenePhase) {
        guard game.gameEndedAt == nil else { return }
        if phase == .active {
            controller?.resume()
        } else {
            controller?.pause()
            countdownValue = nil
        }
        // Restart one structured task for dealing, countdown and expiry.
        taskTrigger += 1
    }

    /// Plays the 3-2-1 overlay. Each iteration explicitly checks for
    /// cancellation before mutating UI state, so a New Game during the
    /// countdown doesn't briefly flash the next number on its way out.
    private func runStartCountdown() async {
        for step in [3, 2, 1] {
            guard !Task.isCancelled else {
                countdownValue = nil
                return
            }
            countdownValue = step
            feedback.cardTap()
            do {
                try await Task.sleep(for: .milliseconds(800))
            } catch {
                countdownValue = nil
                return
            }
        }
        countdownValue = nil
    }

    /// Clears any in-flight countdown UI state. Call before mutating
    /// `taskTrigger` so the parent task's cancellation doesn't race with
    /// the next task's animations.
    private func cancelCountdown() {
        countdownValue = nil
    }

    @State private var rewards: [String] = []

    private func finishRound() {
        guard game.gameEndedAt == nil else { return }
        if let controller {
            let activeSeconds = controller.totalDuration + controller.bonusGranted - controller.remaining
            game.gameStartedAt = Date.now.addingTimeInterval(-activeSeconds)
            controller.pause()
        }
        game.markGameEnded()
        if mode == .timeAttack, !game.isGameOver {
            missedTrioAtExpiry = game.findSetOnBoard()
        }
        let isCurrent = mode != .daily || Calendar.current.isDateInToday(puzzleDate)
        if seed == nil, isCurrent {
            if mode == .daily {
                dailyStore.recordCompletion(score: game.score, trios: game.totalSetsFound,
                                            hints: game.hintsUsed, mistakes: game.mistakes)
            } else if mode == .timeAttack {
                let score = game.score
                wasNewBest = score > (highScoreStore.bestScore(forDuration: duration) ?? 0)
                highScoreStore.record(score: score, durationSeconds: duration)
                if duration == 300 {
                    Task { await gameCenter.submitTimeAttackScore(score) }
                }
            }
            recordSessionIfTrackable()
            rewards = Mastery.record(game: game, hints: game.hintsUsed, mistakes: game.mistakes,
                           dailyStreak: dailyStore.displayedStreak)
        }
        onComplete?(game)
        if wasNewBest { feedback.personalBest() }
        else if mode.usesTimer { feedback.timerExpired() }
        showAudioSheet = false
        showExitConfirm = false
        showNewGameConfirm = false
        showGameOver = true
    }

    /// Persists a `GameSessionRecord` for modes whose duration is meaningful
    /// (i.e. not capped by a timer). Skips Time Attack — its timer
    /// would flatten the chart and drown out other modes.
    private func recordSessionIfTrackable() {
        guard !mode.usesTimer else { return }
        guard let duration = game.gameDurationSeconds, duration > 0 else { return }
        guard game.totalSetsFound > 0 else { return }
        sessionStore.record(GameSessionRecord(
            mode: mode,
            durationSeconds: duration,
            trioCount: game.totalSetsFound,
            date: .now
        ))
    }

    private func runTimerWatcher() async {
        guard mode.usesTimer, let controller else { return }
        while !controller.isFinished, game.gameEndedAt == nil {
            if !didFireTimerWarning && controller.remaining <= 10 && !controller.isPaused {
                didFireTimerWarning = true
                feedback.timerWarning()
            }
            do {
                try await Task.sleep(for: .milliseconds(200))
            } catch {
                return
            }
        }
        if !Task.isCancelled {
            finishRound()
        }
    }

    /// Practice-only: after the configured idle delay, surface two cards from
    /// any valid trio as a passive halo. Re-checks every second and dismisses
    /// itself when the user taps anything (handled in the card-tap closure)
    /// or the board changes (`onChange(of: game.boardSlots)`).
    private func runHintWatcher() async {
        guard mode == .practice else { return }
        while !Task.isCancelled {
            do {
                try await Task.sleep(for: .seconds(1))
            } catch {
                return
            }
            guard hintedCards.isEmpty else { continue }
            guard !game.hasInvalidSelection else { continue }
            guard game.selectedCards.isEmpty else { continue }
            guard game.isGameOver == false else { continue }
            let elapsed = Date.now.timeIntervalSince(lastInteractionTime)
            guard elapsed >= practiceHintDelay else { continue }
            if let trio = game.findSetOnBoard() {
                hintedCards = Set(trio.prefix(2))
                haloPulseToken += 1
            }
        }
    }
}

#Preview {
    GameView(mode: .daily, onExit: {})
        .environment(HighScoreStore())
        .environment(DailyStore())
        .environment(GameSessionStore())
        .environment(FeedbackService())
        .environment(MusicService())
        .environment(GameCenterService())
}
