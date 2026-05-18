//
//  CardChrome.swift
//  Tertia
//
//  Created by Mark Martin on 5/18/26.
//

import SwiftUI

/// Pluggable card rendering surface. Two implementations:
///
/// - `BrandedCardChrome` (default, production): custom Shape rendering
///   with consistent stroke weight. Used by every game mode.
/// - `SymbolCardChrome`: legacy SF Symbol rendering preserved as a
///   reference for snapshot comparison and `#Preview` A/B visualization.
///   Not wired into any production code path.
protocol CardChrome {
    @MainActor
    func artwork(for card: SetCard, size: CGFloat, cardFaceColor: Color) -> AnyView
}

struct BrandedCardChrome: CardChrome {
    @MainActor
    func artwork(for card: SetCard, size: CGFloat, cardFaceColor: Color) -> AnyView {
        AnyView(
            BrandedCardArtwork(
                shape: card.shape,
                fill: card.fill,
                color: card.color,
                size: size,
                cardFaceColor: cardFaceColor
            )
        )
    }
}

struct SymbolCardChrome: CardChrome {
    @MainActor
    func artwork(for card: SetCard, size: CGFloat, cardFaceColor: Color) -> AnyView {
        AnyView(
            Image(systemName: card.shape.systemName(for: card.fill))
                .resizable()
                .scaledToFit()
                .foregroundStyle(card.color.color)
                .frame(width: size, height: size)
        )
    }
}
