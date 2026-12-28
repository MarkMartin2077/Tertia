import Foundation
import Observation

/// Save the order by puzzle-local index. UUIDs are regenerated on launch.
struct TutorialRun: Codable {
    static let key = "tutorial.run.v2"
    var index = 0
    var firstTryCount = 0
    var mistakes = 0
    var usedHint = false
    var predictionStep = 0
    var order: [Int] = []
    var selected: [Int] = []
    var hasDealt: Bool?

    /// Keeps the player's place even when an update changes a lesson's cards.
    /// Only the saved board resets, and the controller deals a fresh one.
    static func load(_ data: Data) -> Self? {
        guard var run = try? JSONDecoder().decode(Self.self, from: data),
              TutorialPuzzles.all.indices.contains(run.index),
              (0...run.index).contains(run.firstTryCount),
              (0...4).contains(run.predictionStep), run.mistakes >= 0 else { return nil }
        let cards = TutorialPuzzles.all[run.index].cards
        guard run.order.sorted() == Array(cards.indices),
              run.selected.count <= 3,
              Set(run.selected).count == run.selected.count,
              run.selected.allSatisfy(cards.indices.contains) else {
            run.order = []
            run.selected = []
            run.hasDealt = nil
            return run
        }
        return run
    }
}

@MainActor
@Observable
final class TutorialController {
    private(set) var currentIndex: Int
    private(set) var firstTryCount: Int
    private(set) var wrongAttempts: Int
    private(set) var predictionStep: Int
    private(set) var usedHint: Bool
    private(set) var hasDealt: Bool
    private(set) var selectedCards: [SetCard]
    private(set) var displayedCards: [SetCard]
    private(set) var verdict: SetExplanation?
    private(set) var isComplete = false
    private(set) var finishedNaturally = false
    let isReplay: Bool
    private let defaults: UserDefaults

    init(resume: TutorialRun? = nil, replay: Int? = nil, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isReplay = replay != nil
        let run = replay.map { TutorialRun(index: $0) } ?? resume ?? TutorialRun()
        currentIndex = run.index
        firstTryCount = run.firstTryCount
        wrongAttempts = run.mistakes
        predictionStep = run.predictionStep
        usedHint = run.usedHint
        hasDealt = run.hasDealt ?? false
        let cards = TutorialPuzzles.all[run.index].cards
        displayedCards = run.order.isEmpty ? TutorialPuzzles.all[run.index].shuffledCards() : run.order.map { cards[$0] }
        selectedCards = run.selected.map { cards[$0] }
        if selectedCards.count == 3 {
            verdict = explain(selectedCards)
        }
    }

    var currentPuzzle: TutorialPuzzle { TutorialPuzzles.all[currentIndex] }
    var needsDeal: Bool { currentPuzzle.dealCount > 0 && !hasDealt }
    var visibleCards: [SetCard] {
        needsDeal ? Array(displayedCards.dropLast(currentPuzzle.dealCount)) : displayedCards
    }
    var isCapstone: Bool { currentIndex == TutorialPuzzles.count - 1 }
    var selectedIds: Set<UUID> { Set(selectedCards.map(\.id)) }
    var isPrediction: Bool { currentPuzzle.index == 6 }
    /// Lesson 6 has its own coaching, the last lesson has no help, and a board
    /// that still needs dealing has no pair to point at.
    var allowsHint: Bool { !isPrediction && !isCapstone && !needsDeal }
    var needsAutomaticHint: Bool { allowsHint && wrongAttempts >= 2 }
    var isVerdictShowing: Bool { verdict != nil }

    func save() {
        guard !isReplay, !isComplete else { return }
        let cards = currentPuzzle.cards
        let run = TutorialRun(index: currentIndex, firstTryCount: firstTryCount,
                              mistakes: wrongAttempts, usedHint: usedHint,
                              predictionStep: predictionStep,
                              order: displayedCards.compactMap { cards.firstIndex(of: $0) },
                              selected: selectedCards.compactMap { cards.firstIndex(of: $0) },
                              hasDealt: hasDealt)
        if let data = try? JSONEncoder().encode(run) {
            defaults.set(data, forKey: TutorialRun.key)
        }
    }

    func select(_ card: SetCard) {
        guard !isComplete, !isVerdictShowing, visibleCards.contains(card) else { return }
        if let existing = selectedCards.firstIndex(of: card) {
            selectedCards.remove(at: existing)
        } else {
            selectedCards.append(card)
            if selectedCards.count == 3 {
                let explanation = explain(selectedCards)
                verdict = explanation
                if !explanation.isSet { wrongAttempts += 1 }
            }
        }
        save()
    }

    func dealThree() {
        guard !isComplete, !isVerdictShowing, needsDeal else { return }
        selectedCards = []
        hasDealt = true
        save()
    }

    func advancePrediction() {
        guard !isComplete, isPrediction, predictionStep < 4 else { return }
        predictionStep += 1
        save()
    }

    func recordMistake() {
        guard !isComplete else { return }
        wrongAttempts += 1
        save()
    }

    func markHintUsed() {
        guard !isComplete else { return }
        usedHint = true
        save()
    }

    func dismissVerdict() {
        guard let result = verdict, !isComplete else { return }
        verdict = nil
        selectedCards = []
        if result.isSet {
            if isReplay {
                isComplete = true
                return
            }
            if wrongAttempts == 0 { firstTryCount += 1 }
            let furthest = max(defaults.integer(forKey: "tutorialFurthestPuzzleReached"),
                               min(currentIndex + 2, TutorialPuzzles.count))
            defaults.set(furthest, forKey: "tutorialFurthestPuzzleReached")
            if isCapstone {
                defaults.set(firstTryCount, forKey: "tutorial.lastFirstTry")
                defaults.set(true, forKey: "hasFinishedTutorial")
                Mastery.finishTutorial(defaults: defaults)
                defaults.removeObject(forKey: TutorialRun.key)
                finishedNaturally = true
                isComplete = true
                return
            }
            currentIndex += 1
            wrongAttempts = 0
            predictionStep = 0
            usedHint = false
            hasDealt = false
            displayedCards = currentPuzzle.shuffledCards()
        }
        save()
    }

    func skip() {
        guard !isComplete else { return }
        save()
        isComplete = true
    }
}
