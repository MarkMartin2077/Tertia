//
//  TutorialPuzzlesTests.swift
//  TertiaTests
//
//  Created by Mark Martin on 5/17/26.
//

import Foundation
import Testing
@testable import Tertia

@Suite("TutorialPuzzles")
struct TutorialPuzzlesTests {

    @Test("There are exactly 12 puzzles, indexed 1 through 12")
    func puzzleCountAndIndices() {
        #expect(TutorialPuzzles.all.count == 12)
        #expect(TutorialPuzzles.all.map(\.index) == Array(1...12))
    }

    @Test("Board size schedule matches spec (4/4/4/4 → 6/6/6 → 8/8/8/9 → 12)")
    func boardSizeSchedule() {
        let expected = [4, 4, 4, 4, 6, 6, 6, 8, 8, 8, 9, 12]
        for (puzzle, size) in zip(TutorialPuzzles.all, expected) {
            #expect(
                puzzle.cards.count == size,
                "puzzle \(puzzle.index) has \(puzzle.cards.count) cards, expected \(size)"
            )
        }
    }

    @Test("Puzzles 1–11 have exactly one valid trio, matching solutionAttributes")
    func exactlyOneSetForSmallPuzzles() {
        for puzzle in TutorialPuzzles.all where puzzle.index < 12 {
            let allTrios = combinations(puzzle.cards, choose: 3)
            let validTrios = allTrios.filter { explain($0).isSet }
            #expect(
                validTrios.count == 1,
                """
                puzzle \(puzzle.index) has \(validTrios.count) valid trios, expected 1.
                Valid trio attribute sets:
                \(validTrios.map { trio in trio.map { SetCardAttributes($0) } }.map { String(describing: $0) }.joined(separator: "\n"))
                """
            )

            guard let trio = validTrios.first else { continue }
            let trioAttrs = Set(trio.map(SetCardAttributes.init))
            let expectedAttrs = Set(puzzle.solutionAttributes)
            #expect(
                trioAttrs == expectedAttrs,
                "puzzle \(puzzle.index) solution attributes don't match the only valid trio on the board"
            )
        }
    }

    @Test("The full board accepts multiple solutions including its example")
    func capstoneHasAtLeastOneValidSet() {
        guard let capstone = TutorialPuzzles.all.first(where: { $0.index == 12 }) else {
            Issue.record("capstone puzzle missing")
            return
        }
        let allTrios = combinations(capstone.cards, choose: 3)
        let validTrios = allTrios.filter { explain($0).isSet }
        #expect(validTrios.count > 1, "capstone should have alternative solutions")

        let solutionAttrs = Set(capstone.solutionAttributes)
        let solutionIsValid = validTrios.contains { trio in
            Set(trio.map(SetCardAttributes.init)) == solutionAttrs
        }
        #expect(
            solutionIsValid,
            "capstone solutionAttributes don't match any valid trio on the board"
        )
    }

    @Test("All cards on each board are attribute-distinct (no duplicate cards)")
    func noDuplicateCardsPerBoard() {
        for puzzle in TutorialPuzzles.all {
            let attrs = puzzle.cards.map(SetCardAttributes.init)
            #expect(
                Set(attrs).count == attrs.count,
                "puzzle \(puzzle.index) has duplicate cards (by attribute)"
            )
        }
    }

    @Test("Every lesson has a prompt except the prediction and the full board")
    func hintCopySchedule() {
        for puzzle in TutorialPuzzles.all {
            if [6, 12].contains(puzzle.index) {
                #expect(puzzle.hint == nil)
            } else {
                #expect(
                    (puzzle.hint ?? "").isEmpty == false,
                    "puzzle \(puzzle.index) is missing a hint"
                )
            }
        }
    }

    @Test("Guided prompts agree with their cards")
    func guidedLessons() {
        let lessons = TutorialPuzzles.all
        #expect(lessons[0].cards.count(where: { $0.color == .red }) == 3)
        #expect(lessons[1].cards.count(where: { $0.shape == .circle }) == 3)
        #expect(lessons[2].cards.count(where: { $0.fill == .empty }) == 3)
        let counting = lessons[4].solutionAttributes
        #expect(Set(counting.map(\.count)).count == 3)
        #expect(Set(counting.map(\.color)).count == 1)
        #expect(Set(counting.map(\.shape)).count == 1)
        #expect(Set(counting.map(\.fill)).count == 1)
        let prediction = lessons[5].solutionAttributes
        #expect(prediction.map(\.count) == [.one, .three, .two])
        #expect(prediction.map(\.color) == [.red, .green, .blue])
        #expect(prediction.map(\.fill) == [.filled, .rightHalf, .empty])
        #expect(prediction.allSatisfy { $0.shape == .triangle })
    }

    @Test("Advanced boards have plausible near misses and no unique group of three by color")
    func advancedLessons() {
        for puzzle in TutorialPuzzles.all where (7...11).contains(puzzle.index) {
            let candidates = combinations(puzzle.cards, choose: 3)
            let nearMisses = candidates.filter { explain($0).failingAttributes.count == 1 }
            #expect(nearMisses.count >= 2)
            let colors = Set(puzzle.solutionAttributes.map(\.color))
            if colors.count == 1 {
                #expect(puzzle.cards.count(where: { colors.contains($0.color) }) > 3)
            }
        }
    }

    @Test("Lesson picker titles are unique and menu uses the actual count")
    func lessonPicker() {
        #expect(Set(TutorialPuzzles.all.map(\.title)).count == TutorialPuzzles.count)
        #expect(GameMode.tutorial.description.contains(String(TutorialPuzzles.count)))
    }

    @Test("The dealing lesson opens without a trio and deals exactly one in")
    func dealingLesson() {
        let lesson = TutorialPuzzles.all[10]
        #expect(lesson.dealCount == 3)
        let opening = Array(lesson.cards.dropLast(3))
        #expect(opening.count == 6)
        #expect(!combinations(opening, choose: 3).contains { explain($0).isSet })
        #expect(TutorialPuzzles.all.count(where: { $0.dealCount > 0 }) == 1)
    }

    @Test("Early prompts highlight the teaching keyword")
    func hintMarkdownBolding() {
        for puzzle in TutorialPuzzles.all where puzzle.index <= 8 && puzzle.index != 6 {
            guard let hint = puzzle.hint else {
                Issue.record("puzzle \(puzzle.index) unexpectedly has nil hint")
                continue
            }
            #expect(
                hint.range(of: #"\*\*[a-z]+\*\*"#, options: .regularExpression) != nil,
                "puzzle \(puzzle.index) hint is missing a **bolded** keyword: \(hint)"
            )
        }
    }
}

/// Returns all unordered k-combinations of `items`. Used to enumerate every
/// 3-card trio in a tutorial board for the "exactly one valid set"
/// invariant.
nonisolated func combinations<T>(_ items: [T], choose k: Int) -> [[T]] {
    guard k > 0 else { return [[]] }
    guard k <= items.count else { return [] }
    if k == items.count { return [items] }

    var result: [[T]] = []
    var indices = Array(0..<k)
    while true {
        result.append(indices.map { items[$0] })

        var i = k - 1
        while i >= 0 && indices[i] == items.count - k + i { i -= 1 }
        if i < 0 { break }
        indices[i] += 1
        for j in (i + 1)..<k {
            indices[j] = indices[j - 1] + 1
        }
    }
    return result
}
