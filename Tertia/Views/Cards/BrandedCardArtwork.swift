//
//  BrandedCardArtwork.swift
//  Tertia
//
//  Created by Mark Martin on 5/18/26.
//

import SwiftUI

/// Renders a single shape glyph with the correct fill state, color, and a
/// consistent 2.5pt stroke weight. The three `CardShape` cases are erased
/// to `AnyShape` so the same fill / stroke / mask pipeline applies to all
/// of them without `@ViewBuilder` having to reason about heterogeneous
/// `some Shape` returns.
struct BrandedCardArtwork: View {
    @AppStorage("contrastInk") private var contrastInk = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    private var ink: Color {
        guard contrastInk || contrast == .increased else { return color.color }
        let dark = scheme == .dark
        switch color {
        case .red: return dark ? Color(red: 1, green: 0.55, blue: 0.47) : Color(red: 0.71, green: 0.04, blue: 0.04)
        case .green: return dark ? Color(red: 0.56, green: 1, blue: 0.65) : Color(red: 0.02, green: 0.40, blue: 0.22)
        case .blue: return dark ? Color(red: 0.53, green: 0.75, blue: 1) : Color(red: 0.06, green: 0.23, blue: 0.75)
        }
    }

    let shape: CardShape
    let fill: CardFill
    let color: CardColor
    /// Side length the artwork should render at. The internal padding
    /// math keeps stroke + fill aligned regardless of size.
    let size: CGFloat

    /// Card-face color shows through the half-fill seam so the divide reads
    /// as paper rather than a hard edge.
    let cardFaceColor: Color

    private static let strokeWidth: CGFloat = 2.5
    private static let seamWidth: CGFloat = 1.0

    var body: some View {
        ZStack {
            fillLayer
            strokeLayer
        }
        .frame(width: size, height: size)
    }

    @ViewBuilder
    private var fillLayer: some View {
        switch fill {
        case .empty:
            EmptyView()
        case .filled:
            anyShape.fill(ink)
        case .rightHalf:
            anyShape
                .fill(ink)
                .mask(
                    HStack(spacing: Self.seamWidth) {
                        Color.clear
                        Color.black
                    }
                )
        }
    }

    private var strokeLayer: some View {
        anyShape.stroke(ink, lineWidth: Self.strokeWidth)
    }

    /// `AnyShape` (iOS 17+) erases the three concrete `Shape` types so the
    /// `fill` / `stroke` call sites can share a single computed property.
    private var anyShape: AnyShape {
        switch shape {
        case .circle:   AnyShape(TertiaCircle())
        case .square:   AnyShape(TertiaSquare())
        case .triangle: AnyShape(TertiaTriangle())
        }
    }
}

// MARK: - Previews

/// 3 × 3 × 3 = 27 combinations of shape × fill × color, rendered at 60pt.
/// Open this preview to evaluate the branded artwork as a whole matrix.
#Preview("Branded matrix") {
    let cream = Color(red: 0.985, green: 0.975, blue: 0.955)
    let columns = [GridItem(.adaptive(minimum: 80), spacing: 12)]
    return ScrollView {
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(CardShape.allCases, id: \.self) { shape in
                ForEach(CardFill.allCases, id: \.self) { fill in
                    ForEach(CardColor.allCases, id: \.self) { color in
                        BrandedCardArtwork(
                            shape: shape,
                            fill: fill,
                            color: color,
                            size: 60,
                            cardFaceColor: cream
                        )
                        .padding(8)
                        .background(cream)
                        .clipShape(.rect(cornerRadius: 8))
                    }
                }
            }
        }
        .padding()
    }
    .background(Color(red: 0.92, green: 0.90, blue: 0.86))
}

/// Branded vs SymbolCardChrome side-by-side for A/B reference. Left column
/// is the new artwork, right column is the legacy SF Symbol rendering.
#Preview("Side-by-side vs symbols") {
    let cream = Color(red: 0.985, green: 0.975, blue: 0.955)
    let branded = BrandedCardChrome()
    let symbols = SymbolCardChrome()
    let cards: [SetCard] = CardShape.allCases.flatMap { shape in
        CardFill.allCases.map { fill in
            SetCard(shape: shape, count: .one, color: .red, fill: fill)
        }
    }
    return ScrollView {
        VStack(spacing: 14) {
            ForEach(cards) { card in
                HStack(spacing: 24) {
                    branded.artwork(for: card, size: 60, cardFaceColor: cream)
                        .padding(8)
                        .background(cream)
                        .clipShape(.rect(cornerRadius: 8))
                    symbols.artwork(for: card, size: 60, cardFaceColor: cream)
                        .padding(8)
                        .background(cream)
                        .clipShape(.rect(cornerRadius: 8))
                }
            }
        }
        .padding()
    }
    .background(Color(red: 0.92, green: 0.90, blue: 0.86))
}
