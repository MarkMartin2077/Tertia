//
//  TutorialPuzzles.swift
//  Tertia
//
//  Created by Mark Martin on 5/17/26.
//

import Foundation

/// The first eleven lessons each have one solution. On the full board,
/// the stored solution is one example and any valid trio passes.
nonisolated enum TutorialPuzzles {
    static let all: [TutorialPuzzle] = [
        TutorialPuzzle(
            index: 1,
            title: "Color",
            solution: [
                SetCard(shape: .circle, count: .one, color: .red, fill: .empty),
                SetCard(shape: .square, count: .two, color: .red, fill: .rightHalf),
                SetCard(shape: .triangle, count: .three, color: .red, fill: .filled)
            ],
            distractors: [
                SetCard(shape: .circle, count: .one, color: .blue, fill: .empty)
            ],
            hint: "Tap the three red cards. Their **color** matches. Everything else is different."
        ),
        TutorialPuzzle(
            index: 2,
            title: "Shape",
            solution: [
                SetCard(shape: .circle, count: .one, color: .red, fill: .empty),
                SetCard(shape: .circle, count: .two, color: .green, fill: .rightHalf),
                SetCard(shape: .circle, count: .three, color: .blue, fill: .filled)
            ],
            distractors: [
                SetCard(shape: .square, count: .one, color: .red, fill: .empty)
            ],
            hint: "Find the three circle cards. The **shape** stays the same while the other attributes change."
        ),
        TutorialPuzzle(
            index: 3,
            title: "Fill",
            solution: [
                SetCard(shape: .circle, count: .one, color: .red, fill: .empty),
                SetCard(shape: .square, count: .two, color: .green, fill: .empty),
                SetCard(shape: .triangle, count: .three, color: .blue, fill: .empty)
            ],
            distractors: [
                SetCard(shape: .circle, count: .one, color: .red, fill: .filled)
            ],
            hint: "Pick the three outlines. Their **fill** is empty, even though the shapes differ."
        ),
        TutorialPuzzle(
            index: 4,
            title: "Count",
            solution: [
                SetCard(shape: .circle, count: .two, color: .red, fill: .empty),
                SetCard(shape: .square, count: .two, color: .green, fill: .rightHalf),
                SetCard(shape: .triangle, count: .two, color: .blue, fill: .filled)
            ],
            distractors: [
                SetCard(shape: .circle, count: .one, color: .red, fill: .empty)
            ],
            hint: "Check the **number** of symbols. All three counts must match or all three must differ."
        ),
        TutorialPuzzle(
            index: 5,
            title: "One difference",
            solution: [
                SetCard(shape: .circle, count: .one, color: .red, fill: .empty),
                SetCard(shape: .circle, count: .two, color: .red, fill: .empty),
                SetCard(shape: .circle, count: .three, color: .red, fill: .empty)
            ],
            distractors: [
                SetCard(shape: .square, count: .one, color: .green, fill: .rightHalf),
                SetCard(shape: .triangle, count: .two, color: .blue, fill: .rightHalf),
                SetCard(shape: .circle, count: .one, color: .green, fill: .rightHalf)
            ],
            hint: "A single difference can be enough. Find a trio where only the **number** changes."
        ),
        TutorialPuzzle(
            index: 6,
            title: "Predict the third",
            solution: [
                SetCard(shape: .triangle, count: .one, color: .red, fill: .filled),
                SetCard(shape: .triangle, count: .three, color: .green, fill: .rightHalf),
                SetCard(shape: .triangle, count: .two, color: .blue, fill: .empty)
            ],
            distractors: [
                SetCard(shape: .triangle, count: .two, color: .red, fill: .empty),
                SetCard(shape: .triangle, count: .three, color: .blue, fill: .empty),
                SetCard(shape: .circle, count: .two, color: .blue, fill: .empty)
            ],
            hint: nil
        ),
        TutorialPuzzle(
            index: 7,
            title: "Check every detail",
            solution: [
                SetCard(shape: .triangle, count: .three, color: .blue, fill: .empty),
                SetCard(shape: .square, count: .three, color: .red, fill: .empty),
                SetCard(shape: .circle, count: .three, color: .green, fill: .empty)
            ],
            distractors: [
                SetCard(shape: .triangle, count: .two, color: .red, fill: .empty),
                SetCard(shape: .triangle, count: .one, color: .blue, fill: .rightHalf),
                SetCard(shape: .triangle, count: .three, color: .blue, fill: .filled)
            ],
            hint: "Find a trio. Check each attribute separately, including **fill**. Two alike and one different fails."
        ),
        TutorialPuzzle(
            index: 8,
            title: "Score a trio",
            solution: [
                SetCard(shape: .circle, count: .three, color: .red, fill: .filled),
                SetCard(shape: .circle, count: .two, color: .red, fill: .rightHalf),
                SetCard(shape: .circle, count: .one, color: .red, fill: .empty)
            ],
            distractors: [
                SetCard(shape: .square, count: .one, color: .red, fill: .empty),
                SetCard(shape: .triangle, count: .three, color: .blue, fill: .filled),
                SetCard(shape: .triangle, count: .two, color: .green, fill: .rightHalf),
                SetCard(shape: .circle, count: .three, color: .blue, fill: .rightHalf),
                SetCard(shape: .triangle, count: .two, color: .blue, fill: .rightHalf)
            ],
            hint: "Find a trio. Harder trios score more **points**."
        ),
        TutorialPuzzle(
            index: 9,
            title: "Build a combo",
            solution: [
                SetCard(shape: .circle, count: .three, color: .red, fill: .empty),
                SetCard(shape: .triangle, count: .two, color: .red, fill: .filled),
                SetCard(shape: .square, count: .one, color: .red, fill: .rightHalf)
            ],
            distractors: [
                SetCard(shape: .square, count: .one, color: .blue, fill: .filled),
                SetCard(shape: .triangle, count: .one, color: .green, fill: .filled),
                SetCard(shape: .triangle, count: .two, color: .red, fill: .rightHalf),
                SetCard(shape: .circle, count: .two, color: .green, fill: .empty),
                SetCard(shape: .circle, count: .three, color: .blue, fill: .filled)
            ],
            hint: "Find a trio at your own pace. In Classic, quick finds in a row build a **combo**."
        ),
        TutorialPuzzle(
            index: 10,
            title: "Test a pair",
            solution: [
                SetCard(shape: .circle, count: .three, color: .green, fill: .empty),
                SetCard(shape: .square, count: .three, color: .red, fill: .rightHalf),
                SetCard(shape: .triangle, count: .three, color: .blue, fill: .filled)
            ],
            distractors: [
                SetCard(shape: .circle, count: .two, color: .red, fill: .empty),
                SetCard(shape: .circle, count: .three, color: .blue, fill: .filled),
                SetCard(shape: .square, count: .one, color: .blue, fill: .rightHalf),
                SetCard(shape: .triangle, count: .one, color: .blue, fill: .filled),
                SetCard(shape: .circle, count: .two, color: .green, fill: .rightHalf)
            ],
            hint: "Pick a pair and picture its third card. If that card is missing, try another pair."
        ),
        TutorialPuzzle(
            index: 11,
            title: "Deal 3",
            solution: [
                SetCard(shape: .triangle, count: .one, color: .blue, fill: .rightHalf),
                SetCard(shape: .square, count: .two, color: .green, fill: .empty),
                SetCard(shape: .circle, count: .three, color: .red, fill: .filled)
            ],
            distractors: [
                SetCard(shape: .circle, count: .two, color: .green, fill: .empty),
                SetCard(shape: .triangle, count: .three, color: .blue, fill: .rightHalf),
                SetCard(shape: .triangle, count: .two, color: .red, fill: .rightHalf),
                SetCard(shape: .triangle, count: .three, color: .green, fill: .empty),
                SetCard(shape: .square, count: .two, color: .blue, fill: .rightHalf),
                SetCard(shape: .circle, count: .one, color: .red, fill: .rightHalf)
            ],
            hint: "Three new cards joined the board. Now find the trio.",
            dealCount: 3
        ),
        TutorialPuzzle(
            index: 12,
            title: "Full board",
            solution: [
                SetCard(shape: .circle, count: .one, color: .red, fill: .empty),
                SetCard(shape: .square, count: .two, color: .red, fill: .rightHalf),
                SetCard(shape: .triangle, count: .three, color: .red, fill: .filled)
            ],
            distractors: [
                SetCard(shape: .circle, count: .two, color: .green, fill: .rightHalf),
                SetCard(shape: .square, count: .three, color: .green, fill: .empty),
                SetCard(shape: .triangle, count: .one, color: .green, fill: .rightHalf),
                SetCard(shape: .circle, count: .three, color: .blue, fill: .rightHalf),
                SetCard(shape: .square, count: .one, color: .blue, fill: .filled),
                SetCard(shape: .triangle, count: .two, color: .blue, fill: .filled),
                SetCard(shape: .circle, count: .one, color: .green, fill: .filled),
                SetCard(shape: .square, count: .three, color: .blue, fill: .rightHalf),
                SetCard(shape: .circle, count: .two, color: .blue, fill: .empty)
            ],
            hint: nil
        )
    ]

    static var count: Int { all.count }

    static func puzzle(at index: Int) -> TutorialPuzzle? {
        all.first { $0.index == index }
    }
}
