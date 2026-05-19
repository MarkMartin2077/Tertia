//
//  GameView.swift
//  Tertia
//
//  Created by Mark Martin on 4/28/26.
//

import SwiftUI

struct GameView: View {
    let mode: GameMode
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
    @State private var hasHandledExpiry = false

    /// Time Attack start-of-round countdown. `nil` when no countdown is
    /// running; otherwise holds the current "3 / 2 / 1" value.
    @State private var countdownValue: Int? = nil
    /// Guards against re-running the start countdown on scene resume — the
    /// 3-2-1 plays once per game session.
    @State private var hasRunStartCountdown = false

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
    private let puzzleDate: Date

    let columnCount = 3
    let cardSpacing = 6.0
    var columns: [GridItem] {
        Array(
            repeating: GridItem(.flexible(), spacing: cardSpacing),
            count: columnCount
        )
    }

    init(mode: GameMode = .normal, onExit: @escaping () -> Void = {}) {
        self.mode = mode
        self.onExit = onExit

        let puzzleDate = Date.now
        self.puzzleDate = puzzleDate

        let deckBuilder: () -> [SetCard]
        if mode == .daily {
            deckBuilder = { DailyPuzzle.deck(for: puzzleDate) }
        } else {
            deckBuilder = SetGame.standardDeck
        }

        self._game = State(initialValue: SetGame(mode: mode, autoDeal: false, deckBuilder: deckBuilder))
        self._controller = State(initialValue: mode.usesTimer ? TimeAttackController() : nil)
    }

    private var shouldShowPracticeVerdict: Bool {
        mode == .practice && game.selectedCards.count == SetGame.setSize
    }

    private var shouldShowDealThreeOverlay: Bool {
        hasDealtInitialBoard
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
                guard isOver, !mode.usesTimer else { return }
                game.markGameEnded()
                if mode == .daily,
                   Calendar.current.isDateInToday(puzzleDate) {
                    dailyStore.recordCompletion(score: game.score)
                }
                recordSessionIfTrackable()
                showGameOver = true
            }
            .onChange(of: game.score) { oldValue, newValue in
                guard newValue > oldValue else { return }
                feedback.validSet()
                pointsToastValue = newValue - oldValue
                pointsToastID += 1
                if mode.awardsTimeBonus, let controller {
                    let added = controller.addTime(controller.perSetBonus)
                    if added > 0 {
                        bonusToastSeconds = Int(added)
                        bonusToastID += 1
                    }
                }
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
                if !hasDealtInitialBoard {
                    await runDealAnimation()
                    if game.boardSlots.count >= SetGame.boardSize {
                        hasDealtInitialBoard = true
                        await startTimerIfNeeded()
                    }
                }
                async let timer: Void = runTimerWatcher()
                async let hint: Void = runHintWatcher()
                _ = await (timer, hint)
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
            } else {
                Label("\(game.deck.count)", systemImage: "rectangle.stack")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Deck")
                    .accessibilityValue("\(game.deck.count) cards remaining")
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 16)
    }

    private var scoreChip: some View {
        let comboActive = game.multiplier > 1
        return HStack(spacing: 6) {
            Text("Score: \(game.score)")
                .font(.largeTitle.bold())
                .contentTransition(.numericText())
            if comboActive {
                Text("×\(game.multiplier)")
                    .font(.title3.bold())
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Color.orange.opacity(0.18), in: .capsule)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.25), value: game.multiplier)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Score \(game.score)")
        .accessibilityValue(comboActive ? "Combo multiplier ×\(game.multiplier)" : "")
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
            Task { await runDealThreeAnimation() }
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
                        feedback.cardTap()
                        lastInteractionTime = .now
                        if !hintedCards.isEmpty { hintedCards = [] }
                        game.select(card)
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
            if mode.allowsHint {
                Button("Hint", systemImage: "lightbulb") {
                    feedback.hintTap()
                    if !game.showHint() {
                        showNoHintAlert = true
                    }
                }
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
        mode.usesTimer ? nil : game.boardSlots.count
    }

    @ViewBuilder
    private var gameOverSheet: some View {
        if mode == .daily {
            DailyGameOverSheet(
                date: .now,
                score: game.score,
                streak: dailyStore.displayedStreak,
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
                bestScore: highScoreStore.bestScore(forDuration: Int(controller?.totalDuration ?? 0)),
                isNewBest: wasNewBest,
                fastestSetSeconds: game.fastestSetSeconds,
                longestStreak: game.longestStreak >= 2 ? game.longestStreak : nil,
                strandedCardCount: strandedCardCount,
                totalTriosFound: game.totalSetsFound,
                gameDurationSeconds: game.gameDurationSeconds,
                averageTimeBetweenSetsSeconds: game.averageTimeBetweenSetsSeconds,
                missedTrio: missedTrioAtExpiry,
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
        game.clearBoard()
        if mode.usesTimer {
            controller = TimeAttackController()
        }
        wasNewBest = false
        hasDealtInitialBoard = false
        didFireTimerWarning = false
        hasHandledExpiry = false
        missedTrioAtExpiry = nil
        taskTrigger += 1
    }

    private func runDealThreeAnimation() async {
        guard game.canDealThree else { return }
        feedback.dealDeck()
        let dealInterval: Duration = .milliseconds(110)
        for i in 0..<SetGame.setSize {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) {
                _ = game.dealOne()
            }
            if i < SetGame.setSize - 1 {
                do {
                    try await Task.sleep(for: dealInterval)
                } catch {
                    return
                }
            }
        }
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
        guard mode.usesTimer, let controller else { return }
        switch phase {
        case .active:
            // If the user backgrounded mid-deal, the .task block skipped the
            // initial start() — kick it off now that we're foregrounded.
            if hasDealtInitialBoard, !controller.hasStarted {
                Task { await startTimerIfNeeded() }
            } else {
                controller.resume()
            }
        case .background, .inactive:
            controller.pause()
        @unknown default:
            break
        }
    }

    /// Plays the 3-2-1 countdown (once per game) then starts the timer.
    /// Skipped when the scene isn't active, so backgrounding mid-deal still
    /// defers to the scene-active path on return.
    ///
    /// Critical ordering: `hasRunStartCountdown` is set to `true` ONLY after
    /// the cancellation guard, so a cancelled run (New Game / exit) doesn't
    /// stomp on the fresh state the next start will rely on.
    private func startTimerIfNeeded() async {
        guard mode.usesTimer,
              let controller,
              !controller.hasStarted,
              scenePhase == .active else { return }

        if !hasRunStartCountdown {
            await runStartCountdown()
            // Bail if the task was cancelled or scene went inactive during
            // the countdown. Do NOT flip hasRunStartCountdown — leaving it
            // false lets a follow-up start (New Game, scene resume) play
            // the countdown fresh.
            guard !Task.isCancelled, scenePhase == .active else {
                countdownValue = nil
                return
            }
            hasRunStartCountdown = true
        }

        controller.start()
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
        hasRunStartCountdown = false
    }

    private func handleTimerExpiry() {
        guard let controller else { return }
        guard !hasHandledExpiry else { return }
        hasHandledExpiry = true
        game.markGameEnded()
        let finalScore = game.score
        let duration = Int(controller.totalDuration)

        // Capture a missed trio for Time Attack so the sheet can offer
        // a teaching disclosure regardless of how many the player
        // already found — there's almost always one more on the board
        // and seeing it is useful even after a strong run. The board
        // snapshot is taken before any teardown so the cards surfaced
        // are exactly the ones the player was looking at when the
        // timer hit zero. `findSetOnBoard()` returns nil when no valid
        // trio remains; the disclosure self-hides in that case.
        if mode == .timeAttack {
            missedTrioAtExpiry = game.findSetOnBoard()
        }

        switch mode {
        case .daily:
            // Only credit the streak if the puzzle's day still matches today.
            // Guards against opening before midnight and finishing after.
            if Calendar.current.isDateInToday(puzzleDate) {
                dailyStore.recordCompletion(score: finalScore)
            }
        case .timeAttack:
            let priorBest = highScoreStore.bestScore(forDuration: duration) ?? 0
            wasNewBest = finalScore > priorBest && finalScore > 0
            highScoreStore.record(score: finalScore, durationSeconds: duration)
            Task { await gameCenter.submitTimeAttackScore(finalScore) }
        default:
            break
        }

        recordSessionIfTrackable()

        if mode == .timeAttack && wasNewBest {
            feedback.personalBest()
        } else {
            feedback.timerExpired()
        }
        showGameOver = true
    }

    /// Persists a `GameSessionRecord` for modes whose duration is meaningful
    /// (i.e. not capped by a timer). Skips Time Attack — its 5-minute cap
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
        // The watcher is a no-op until the controller starts. There are
        // legitimate reasons we can land here without a started controller:
        // - Backgrounded mid-deal (resume will trigger a fresh start)
        // - User exited mid-countdown (task was just cancelled, view is
        //   about to dismiss)
        // - First entry while the countdown is still running
        // In every case, returning early is the correct behavior.
        guard controller.hasStarted else { return }
        while !controller.isFinished {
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
            handleTimerExpiry()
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
