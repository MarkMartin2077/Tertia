//
//  SetCardLayoutView.swift
//  Tertia
//
//  Created by Mark Martin on 4/28/26.
//

import SwiftUI

private struct PulseValues {
    var scale: CGFloat
    var opacity: Double
}

struct SetCardLayoutView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let card: SetCard
    /// When `nil` (the default for board cards), the size is picked from
    /// the horizontal size class — 32pt on iPhone-class containers, 64pt
    /// on iPad-class containers. iPad split-view at narrow widths reports
    /// `.compact` and correctly falls back to 32pt. Pass an explicit value
    /// only for fixed-size contexts — `ExampleCard` (onboarding hints)
    /// intentionally uses a smaller fixed size.
    var symbolSize: Double? = nil
    var pulsesShape: Bool = false
    var pulsesColor: Bool = false
    var pulseToken: Int = 0
    /// Pluggable rendering surface. Defaults to the branded Shape-based
    /// artwork — `SymbolCardChrome` is preserved for preview comparisons.
    var chrome: CardChrome = BrandedCardChrome()
    /// Card-face color passed through to the chrome so half-fill seams can
    /// blend into the paper. Defaults to the warm cream the card faces use
    /// at their bottom edge; light enough to disappear on either ivory or
    /// dark slate cardstock.
    var cardFaceColor: Color = Color(red: 0.985, green: 0.975, blue: 0.955)
    let horizontalSpacing = 5.0
    let verticalSpacing = 2.0

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private var resolvedSymbolSize: Double {
        if let symbolSize { return symbolSize }
        return horizontalSizeClass == .regular ? 64 : 32
    }

    var body: some View {
        layout
            .accessibilityElement(children: .combine)
            .accessibilityLabel(accessibilityLabel(for: card))
            .accessibilityAddTraits(.isStaticText)
    }

    @ViewBuilder
    private var layout: some View {
        switch card.count {
        case .one:
            symbol
        case .two:
            HStack(spacing: horizontalSpacing) {
                symbol
                symbol
            }
        case .three:
            VStack(spacing: verticalSpacing) {
                symbol

                HStack(spacing: horizontalSpacing) {
                    symbol
                    symbol
                }
            }
        }
    }

    /// One shape glyph. The chrome produces the visual; the surrounding
    /// `keyframeAnimator` reproduces the pulse-shape / pulse-color hint
    /// affordances that used to live in `SetSymbolView`.
    private var symbol: some View {
        chrome
            .artwork(
                for: card,
                size: CGFloat(resolvedSymbolSize),
                cardFaceColor: cardFaceColor
            )
            .keyframeAnimator(
                initialValue: PulseValues(scale: 1.0, opacity: 1.0),
                trigger: reduceMotion ? 0 : pulseToken
            ) { content, value in
                content
                    .scaleEffect(value.scale)
                    .opacity(value.opacity)
            } keyframes: { _ in
                KeyframeTrack(\.scale) {
                    if pulsesShape && !reduceMotion {
                        CubicKeyframe(1.08, duration: 0.18)
                        CubicKeyframe(1.0, duration: 0.18)
                        CubicKeyframe(1.08, duration: 0.18)
                        CubicKeyframe(1.0, duration: 0.18)
                    } else {
                        LinearKeyframe(1.0, duration: 0.72)
                    }
                }
                KeyframeTrack(\.opacity) {
                    if pulsesColor && !reduceMotion {
                        CubicKeyframe(0.4, duration: 0.18)
                        CubicKeyframe(1.0, duration: 0.18)
                        CubicKeyframe(0.4, duration: 0.18)
                        CubicKeyframe(1.0, duration: 0.18)
                    } else {
                        LinearKeyframe(1.0, duration: 0.72)
                    }
                }
            }
    }

    /// VoiceOver-friendly description. The custom `Shape` primitives carry
    /// no semantic info, so we synthesize one from the card's attributes.
    /// Example outputs: "one red empty circle", "two green half squares",
    /// "three blue filled triangles."
    private func accessibilityLabel(for card: SetCard) -> String {
        let count = card.count.displayName
        let fillDescription = card.fill.displayName
        let shapeWord = card.count == .one
            ? card.shape.displayName
            : card.shape.pluralForm
        return "\(count) \(card.color.displayName) \(fillDescription) \(shapeWord)"
    }
}

#Preview {
    SetCardLayoutView(card: .example)
}
