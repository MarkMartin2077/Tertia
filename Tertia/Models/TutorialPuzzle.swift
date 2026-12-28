//
//  TutorialPuzzle.swift
//  Tertia
//
//  Created by Mark Martin on 5/17/26.
//

import Foundation

/// Keep the authored order for pair prediction. The controller shuffles
/// the display order independently of this reference solution.
nonisolated struct TutorialPuzzle: Identifiable {
    let index: Int
    let title: String
    let cards: [SetCard]
    let solutionAttributes: [SetCardAttributes]
    let hint: String?
    /// How many trailing cards stay in the deck until the player deals. The
    /// solution's last card is among them, so the opening board has no trio.
    let dealCount: Int

    var id: Int { index }

    init(index: Int, title: String, solution: [SetCard], distractors: [SetCard], hint: String?, dealCount: Int = 0) {
        self.index = index
        self.title = title
        if dealCount > 0, let last = solution.last {
            self.cards = solution.dropLast() + distractors + [last]
        } else {
            self.cards = solution + distractors
        }
        self.dealCount = dealCount
        self.solutionAttributes = solution.map(SetCardAttributes.init)
        self.hint = hint
    }

    /// Dealt cards stay last so they join the end of the board, as in Classic.
    func shuffledCards() -> [SetCard] {
        cards.dropLast(dealCount).shuffled() + cards.suffix(dealCount)
    }
}

/// Value-equal projection of a `SetCard` for matching puzzle solutions.
/// `SetCard.id` is a fresh UUID per instance, so solutions referenced by
/// UUID would silently break the moment a card is rebuilt.
nonisolated struct SetCardAttributes: Hashable {
    let shape: CardShape
    let count: CardCount
    let color: CardColor
    let fill: CardFill

    init(shape: CardShape, count: CardCount, color: CardColor, fill: CardFill) {
        self.shape = shape
        self.count = count
        self.color = color
        self.fill = fill
    }

    init(_ card: SetCard) {
        self.shape = card.shape
        self.count = card.count
        self.color = card.color
        self.fill = card.fill
    }
}
