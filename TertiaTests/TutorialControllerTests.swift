//
//  TutorialControllerTests.swift
//  TertiaTests
//
//  Created by Mark Martin on 5/17/26.
//

import Foundation
import Testing
@testable import Tertia

@MainActor
@Suite("TutorialController")
struct TutorialControllerTests {
    private let defaults = UserDefaults(suiteName: "TutorialTests.\(UUID().uuidString)")!

    private func resume() throws -> TutorialController {
        let data = try #require(defaults.data(forKey: TutorialRun.key))
        let run = try #require(TutorialRun.load(data))
        return TutorialController(resume: run, defaults: defaults)
    }

    private func solve(_ controller: TutorialController) {
        controller.dealThree()
        let puzzle = controller.currentPuzzle
        for card in puzzle.cards where puzzle.solutionAttributes.contains(SetCardAttributes(card)) {
            controller.select(card)
        }
    }

    @Test("Resume preserves the board and a wrong verdict without counting the error twice")
    func retryInPlace() throws {
        let initial = TutorialController(defaults: defaults)
        let board = initial.displayedCards
        let cards = initial.currentPuzzle.cards
        for index in [0, 1, 3] { initial.select(cards[index]) }
        initial.skip()
        let restored = try resume()
        #expect(restored.verdict?.isSet == false)
        #expect(restored.wrongAttempts == 1)
        #expect(restored.displayedCards == board)
        restored.dismissVerdict()
        #expect(restored.displayedCards == board)
        solve(restored)
        let solved = try resume()
        #expect(solved.verdict?.isSet == true)
        solved.dismissVerdict()
        #expect(solved.firstTryCount == 0)
        #expect(solved.wrongAttempts == 0)
        solve(solved)
        solved.dismissVerdict()
        #expect(try resume().firstTryCount == 1)
    }

    @Test("Dealing adds three cards, keeps the rest in place and survives a pause")
    func dealThree() throws {
        let initial = TutorialController(resume: TutorialRun(index: 10), defaults: defaults)
        let opening = initial.visibleCards
        #expect(opening.count == 6)
        let hidden = try #require(initial.displayedCards.last)
        initial.select(hidden)
        #expect(initial.selectedCards.isEmpty)
        initial.save()
        #expect(try resume().visibleCards.count == 6)

        initial.dealThree()
        #expect(initial.visibleCards.count == 9)
        #expect(Array(initial.visibleCards.prefix(6)) == opening)
        let restored = try resume()
        #expect(restored.visibleCards.count == 9)
        solve(restored)
        #expect(restored.verdict?.isSet == true)
        restored.dismissVerdict()
        #expect(restored.currentIndex == 11)
        #expect(restored.visibleCards.count == 12)
    }

    @Test("An update that changes a lesson's cards keeps the player's place")
    func changedLesson() throws {
        let stale = TutorialRun(index: 10, firstTryCount: 7, mistakes: 1, order: [0, 1, 2], selected: [9])
        let run = try #require(TutorialRun.load(JSONEncoder().encode(stale)))
        let controller = TutorialController(resume: run, defaults: defaults)
        #expect(controller.currentIndex == 10)
        #expect(controller.firstTryCount == 7)
        #expect(controller.wrongAttempts == 1)
        #expect(controller.selectedCards.isEmpty)
        #expect(controller.visibleCards.count == 6)
        #expect(TutorialRun.load(Data("nonsense".utf8)) == nil)
    }

    @Test("Two misses earn an automatic hint, except where there is no pair to show")
    func automaticHint() {
        for (index, expected) in [(4, true), (5, false), (10, false), (11, false)] {
            let controller = TutorialController(resume: TutorialRun(index: index), defaults: defaults)
            controller.recordMistake()
            #expect(!controller.needsAutomaticHint)
            controller.recordMistake()
            #expect(controller.needsAutomaticHint == expected, "lesson \(index + 1)")
        }
    }

    @Test("Any valid trio finishes the full board")
    func alternativeFinish() throws {
        let controller = TutorialController(resume: TutorialRun(index: 11), defaults: defaults)
        let example = Set(controller.currentPuzzle.solutionAttributes)
        let trio = try #require(combinations(controller.visibleCards, choose: 3).first {
            explain($0).isSet && Set($0.map(SetCardAttributes.init)) != example
        })
        for card in trio { controller.select(card) }
        controller.dismissVerdict()
        #expect(controller.finishedNaturally)
    }

    @Test("Replaying the final puzzle cannot alter progress or award the badge")
    func replayDoesNotGraduate() throws {
        let initial = TutorialController(defaults: defaults)
        initial.select(initial.currentPuzzle.cards[0])
        let replay = TutorialController(replay: TutorialPuzzles.count - 1, defaults: defaults)
        solve(replay)
        replay.dismissVerdict()
        #expect(replay.isComplete)
        #expect(!replay.finishedNaturally)
        #expect(!defaults.bool(forKey: "hasFinishedTutorial"))
        #expect(defaults.data(forKey: Mastery.key) == nil)
        #expect(try resume().selectedCards == initial.selectedCards)
    }

    @Test("Prediction steps and hints survive a pause")
    func prediction() throws {
        let initial = TutorialController(defaults: defaults)
        for _ in 0..<5 {
            solve(initial)
            initial.dismissVerdict()
        }
        initial.advancePrediction()
        initial.markHintUsed()
        initial.recordMistake()
        let restored = try resume()
        #expect(restored.currentIndex == 5)
        #expect(restored.predictionStep == 1)
        #expect(restored.usedHint)
        #expect(restored.wrongAttempts == 1)
        for _ in 0..<5 { restored.advancePrediction() }
        #expect(restored.predictionStep == 4)
        solve(restored)
        restored.dismissVerdict()
        #expect(restored.predictionStep == 0)
        #expect(!restored.usedHint)
        #expect(restored.firstTryCount == 5)
    }


    @Test("Fresh controller starts on puzzle 1 with no selection or verdict")
    func freshState() {
        let controller = TutorialController(defaults: defaults)
        #expect(controller.currentIndex == 0)
        #expect(controller.selectedCards.isEmpty)
        #expect(controller.verdict == nil)
        #expect(controller.isComplete == false)
        #expect(controller.finishedNaturally == false)
    }

    @Test("Tapping the same card toggles it off")
    func toggleSelection() {
        let controller = TutorialController(defaults: defaults)
        let card = controller.currentPuzzle.cards[0]
        controller.select(card)
        #expect(controller.selectedCards.count == 1)
        controller.select(card)
        #expect(controller.selectedCards.isEmpty)
        #expect(controller.verdict == nil)
    }

    @Test("Selecting 3 cards produces a verdict")
    func verdictOnThirdSelection() {
        let controller = TutorialController(defaults: defaults)
        let cards = controller.currentPuzzle.cards
        controller.select(cards[0])
        controller.select(cards[1])
        #expect(controller.verdict == nil)
        controller.select(cards[2])
        #expect(controller.verdict != nil)
    }

    @Test("Wrong pick → verdict, no advance, unlimited retries")
    func wrongPickHasNoConsequence() {
        let controller = TutorialController(defaults: defaults)
        let puzzle = controller.currentPuzzle

        // Plant a wrong trio: any 3 cards that don't match the solution.
        let solutionSet = Set(puzzle.solutionAttributes)
        let wrongCards = puzzle.cards
            .filter { !solutionSet.contains(SetCardAttributes($0)) }
        // Puzzle 1 has 4 cards, 3 in solution + 1 distractor. Need 3 wrong;
        // pick the distractor + 2 solution cards so the trio is invalid.
        let invalid = [wrongCards[0], puzzle.cards[0], puzzle.cards[1]]
        let invalidExplanation = explain(invalid)
        #expect(invalidExplanation.isSet == false, "test setup expected an invalid trio")

        for card in invalid {
            controller.select(card)
        }
        #expect(controller.verdict?.isSet == false)
        #expect(controller.currentIndex == 0)

        controller.dismissVerdict()
        #expect(controller.verdict == nil)
        #expect(controller.selectedCards.isEmpty)
        #expect(controller.currentIndex == 0)
        #expect(controller.isComplete == false)

        // Repeat 10x to confirm no retry limit.
        for _ in 0..<10 {
            for card in invalid { controller.select(card) }
            controller.dismissVerdict()
        }
        #expect(controller.currentIndex == 0)
        #expect(controller.isComplete == false)
    }

    @Test("Correct pick → advances to next puzzle on verdict dismiss")
    func correctPickAdvances() {
        let controller = TutorialController(defaults: defaults)
        let puzzle = controller.currentPuzzle
        let solution = puzzle.cards
            .filter { puzzle.solutionAttributes.contains(SetCardAttributes($0)) }
        #expect(solution.count == 3)

        for card in solution { controller.select(card) }
        #expect(controller.verdict?.isSet == true)

        controller.dismissVerdict()
        #expect(controller.currentIndex == 1)
        #expect(controller.verdict == nil)
        #expect(controller.selectedCards.isEmpty)
    }

    @Test("Skip → isComplete true, finishedNaturally false, no completion sheet")
    func skipExitsCleanly() {
        let controller = TutorialController(defaults: defaults)
        controller.skip()
        #expect(controller.isComplete == true)
        #expect(controller.finishedNaturally == false)
    }

    @Test("Capstone correct pick → finishedNaturally true")
    func capstoneCompletesNaturally() {
        let controller = TutorialController(defaults: defaults)
        // Drive through all puzzles.
        for _ in 0..<TutorialPuzzles.count {
            solve(controller)
            controller.dismissVerdict()
        }
        #expect(controller.isComplete == true)
        #expect(controller.finishedNaturally == true)
        #expect(controller.firstTryCount == TutorialPuzzles.count)
        #expect(defaults.bool(forKey: "hasFinishedTutorial"))
        #expect(defaults.data(forKey: TutorialRun.key) == nil)
        let progress = Mastery.load(defaults.data(forKey: Mastery.key) ?? Data())
        #expect(progress.badges.contains { $0.id == "Trio Scholar" && $0.earned })
    }

    @Test("Furthest puzzle reached updates monotonically and persists to UserDefaults")
    func furthestPuzzleReachedTracking() {
        // Clear any persisted value from prior test runs
        defaults.removeObject(forKey: "tutorialFurthestPuzzleReached")

        let controller = TutorialController(defaults: defaults)
        #expect(defaults.integer(forKey: "tutorialFurthestPuzzleReached") == 0)

        // Solve puzzle 1 → should record reaching puzzle 2
        let puzzle1 = controller.currentPuzzle
        let solution = puzzle1.cards.filter { puzzle1.solutionAttributes.contains(SetCardAttributes($0)) }
        for card in solution { controller.select(card) }
        controller.dismissVerdict()
        #expect(defaults.integer(forKey: "tutorialFurthestPuzzleReached") == 2)

        // Clean up
        defaults.removeObject(forKey: "tutorialFurthestPuzzleReached")
    }

    @Test("Cannot select while verdict is showing")
    func selectionLockedDuringVerdict() {
        let controller = TutorialController(defaults: defaults)
        let cards = controller.currentPuzzle.cards
        controller.select(cards[0])
        controller.select(cards[1])
        controller.select(cards[2])
        #expect(controller.verdict != nil)

        let countBefore = controller.selectedCards.count
        controller.select(cards[0])
        #expect(controller.selectedCards.count == countBefore)
    }
}
