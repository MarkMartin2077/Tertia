//
//  SetCard.swift
//  Tertia
//
//  Created by Mark Martin on 4/28/26.
//

import Foundation

nonisolated struct SetCard: Identifiable, Hashable, Codable {
    let id: UUID
    var shape: CardShape
    var count: CardCount
    var color: CardColor
    var fill: CardFill

    /// Designated init — preserves the UUID-default behavior callers rely on.
    init(
        id: UUID = UUID(),
        shape: CardShape,
        count: CardCount,
        color: CardColor,
        fill: CardFill
    ) {
        self.id = id
        self.shape = shape
        self.count = count
        self.color = color
        self.fill = fill
    }

    static let example = SetCard(shape: .circle, count: .two, color: .red, fill: .filled)
}
