//
//  SetCardView.swift
//  Tertia
//
//  Created by Mark Martin on 4/28/26.
//

import SwiftUI

struct SetCardView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let card: SetCard
    let isSelected: Bool
    let isInvalid: Bool
    var pulsingAttributes: Set<CardAttribute> = []
    var pulseToken: Int = 0
    var isHaloed: Bool = false
    var haloPulseToken: Int = 0
    /// Mode-tinted color used for selection border, shadow, and crescendo halo.
    /// Defaults to `.yellow` for backwards compatibility with existing callers.
    var selectionColor: Color = .yellow
    /// Total number of cards currently selected on the board (0–3).
    /// Drives the selection-halo crescendo when `isSelected` is true.
    var selectionCount: Int = 0
    /// Optional verdict-tinted border drawn on top of every other emphasis
    /// stack. Used by the tutorial to outline the selected trio on the
    /// board while the verdict is on-screen. Nil in normal play.
    var verdictOutlineColor: Color? = nil
    let action: () -> Void

    @State private var haloBreath: Bool = false

    private static let cornerRadius: CGFloat = 16

    private var pulsesShape: Bool {
        !pulsingAttributes.isDisjoint(with: [.shape, .count, .fill])
    }

    private var pulsesColor: Bool {
        pulsingAttributes.contains(.color)
    }

    /// Halo only renders when the card isn't already in a selection or invalid state.
    private var showsHalo: Bool {
        isHaloed && !isSelected && !isInvalid
    }

    private var haloOpacity: Double {
        guard showsHalo else { return 0 }
        if reduceMotion { return 0.5 }
        return haloBreath ? 0.7 : 0.3
    }

    /// Selection-halo opacity ramps with how close the player is to a full trio.
    /// 0 when not selected or no other cards picked yet; intensifies as
    /// `selectionCount` approaches 3 so the player feels the crescendo.
    private var selectionHaloOpacity: Double {
        guard isSelected, selectionCount > 0 else { return 0 }
        switch selectionCount {
        case 1: return 0.35
        case 2: return 0.55
        default: return 0.78   // 3+
        }
    }

    var body: some View {
        Button(action: action) {
            GeometryReader { proxy in
                // Keep every count at the same scale and fit even the three-symbol
                // stack on crowded 18- and 21-card boards.
                let isRegular = horizontalSizeClass == .regular
                let maximum: CGFloat = isRegular ? 64 : 32
                // An open iPhone Duo has short, wide cards, so large symbols need a margin.
                let verticalInset: CGFloat = isRegular ? 18 : 2
                let available = min(proxy.size.width - 5, proxy.size.height - verticalInset)
                SetCardLayoutView(
                    card: card,
                    symbolSize: Double(max(1, min(maximum, available / 2))),
                    pulsesShape: pulsesShape,
                    pulsesColor: pulsesColor,
                    pulseToken: pulseToken
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
                .padding(5)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(cardFace)
                .overlay(alignment: .topLeading) { ColorInitial(color: card.color) }
                .overlay(alignment: .topTrailing) {
                    if isInvalid || isSelected {
                        Image(systemName: isInvalid ? "xmark.circle.fill" : "checkmark.circle.fill")
                            .font(.caption.bold())
                            // Cards don't grow with text, so a larger badge would hide the symbols.
                            .dynamicTypeSize(...DynamicTypeSize.xLarge)
                            .foregroundStyle(isInvalid ? Color.red : Color.primary)
                            .background(.background, in: .circle)
                            .padding(6)
                            .accessibilityHidden(true)
                    }
                }
                .overlay { topGleam.allowsHitTesting(false) }
                .overlay(alignment: .top) {
                    // Inset shadow along the top edge — subtle printed-paper
                    // feel. ~2pt tall, 4% black fading to clear.
                    LinearGradient(
                        colors: [Color.black.opacity(0.04), .clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 2)
                    .blur(radius: 1)
                    .allowsHitTesting(false)
                }
                .overlay {
                    // Hairline printed edge — only when no other emphasis applies
                    if !isSelected && !isInvalid && !showsHalo {
                        RoundedRectangle(cornerRadius: Self.cornerRadius)
                            .strokeBorder(hairlineColor, lineWidth: 0.5)
                    }
                }
                .overlay {
                    // Slow-glow practice halo — passive teaching cue
                    if showsHalo {
                        RoundedRectangle(cornerRadius: Self.cornerRadius)
                            .strokeBorder(.orange, lineWidth: 2)
                            .opacity(haloOpacity)
                    }
                }
                .overlay {
                    // Selection-crescendo halo — intensifies as the player nears
                    // a full trio. Suppressed when invalid so the red emphasis
                    // owns the visual state alone (otherwise the mint/indigo halo
                    // fights with the red border/shadow and reads as noise).
                    if isSelected && !isInvalid && selectionCount > 0 {
                        RoundedRectangle(cornerRadius: Self.cornerRadius)
                            .strokeBorder(
                                selectionColor.opacity(selectionHaloOpacity * 0.6),
                                lineWidth: 6
                            )
                            .blur(radius: 4)
                            .animation(.easeInOut(duration: 0.2), value: selectionHaloOpacity)
                    }
                }
                .overlay {
                    // Selection / invalid border sits on top
                    if isSelected || isInvalid {
                        RoundedRectangle(cornerRadius: Self.cornerRadius)
                            .strokeBorder(emphasisBorderColor, lineWidth: 3)
                    }
                }
                .overlay {
                    // Verdict outline — drawn last so it sits above selection
                    // emphasis. Used by the tutorial to call out the trio
                    // on the board while the verdict is on screen.
                    if let verdictOutlineColor {
                        RoundedRectangle(cornerRadius: Self.cornerRadius)
                            .strokeBorder(verdictOutlineColor, lineWidth: 2.5)
                    }
                }
                .clipShape(.rect(cornerRadius: Self.cornerRadius))
                // Always-on contact shadow — card resting on the board
                .shadow(color: contactShadowColor, radius: 6, x: 0, y: 3)
                // Halo glow when active (no selection)
                .shadow(
                    color: showsHalo ? .orange.opacity(0.4 * haloOpacity) : .clear,
                    radius: 12
                )
                // Selection / invalid glow stacks below the contact shadow
                .shadow(color: emphasisShadowColor, radius: emphasisShadowRadius)
        }
        // Touch-down haptic was considered here (would require
        // `simultaneousGesture(DragGesture(minimumDistance: 0))`), but deferred
        // to avoid conflicts with `LazyVGrid` scroll/hit-testing. The existing
        // `cardTap` haptic continues to fire from the Button action.
        .buttonStyle(CardPressStyle(reduceMotion: reduceMotion))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityValue(isInvalid ? "Invalid trio" : (showsHalo ? "Hint" : ""))
        .id(card.id)
        .onChange(of: showsHalo) { _, isOn in
            if isOn && !reduceMotion {
                haloBreath = false
                withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                    haloBreath = true
                }
            } else {
                haloBreath = false
            }
        }
        .onChange(of: haloPulseToken) { _, _ in
            // Re-trigger the breath animation when the hint resets to a new pair.
            guard showsHalo, !reduceMotion else { return }
            haloBreath = false
            withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                haloBreath = true
            }
        }
        .onAppear {
            guard showsHalo, !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                haloBreath = true
            }
        }
    }

    // MARK: - Card face

    private var cardFace: some View {
        LinearGradient(
            colors: [cardFaceTop, cardFaceBottom],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var cardFaceTop: Color {
        colorScheme == .dark
            ? Color(red: 0.165, green: 0.165, blue: 0.180)   // warm slate
            : Color(red: 1.000, green: 0.997, blue: 0.988)   // ivory
    }

    private var cardFaceBottom: Color {
        colorScheme == .dark
            ? Color(red: 0.120, green: 0.120, blue: 0.135)
            : Color(red: 0.985, green: 0.975, blue: 0.955)   // warm cream
    }

    private var topGleam: some View {
        LinearGradient(
            colors: [
                Color.white.opacity(colorScheme == .dark ? 0.04 : 0.35),
                .clear
            ],
            startPoint: .top,
            endPoint: .center
        )
    }

    // MARK: - Borders

    private var hairlineColor: Color {
        colorScheme == .dark
            ? Color(red: 0.85, green: 0.82, blue: 0.78).opacity(0.18)
            : Color(red: 0.35, green: 0.28, blue: 0.20).opacity(0.18)
    }

    private var emphasisBorderColor: Color {
        if isInvalid { return .red }
        if isSelected { return selectionColor }
        return .clear
    }

    // MARK: - Shadows

    private var contactShadowColor: Color {
        Color.black.opacity(colorScheme == .dark ? 0.50 : 0.13)
    }

    private var emphasisShadowColor: Color {
        if isInvalid { return .red.opacity(0.7) }
        // Yellow tolerates a 0.7 shadow without muddying; deeper hues
        // (e.g. indigo for Tutorial) get a slightly lighter shadow so the
        // glow reads as light rather than ink.
        if isSelected { return selectionColor.opacity(selectionColor == .yellow ? 0.7 : 0.55) }
        return .clear
    }

    private var emphasisShadowRadius: CGFloat {
        (isSelected || isInvalid) ? 8 : 0
    }
}

#Preview("Idle") {
    SetCardView(card: .example, isSelected: false, isInvalid: false) { }
        .frame(width: 160, height: 220)
        .padding()
}

#Preview("Selected · Yellow · 1 picked") {
    SetCardView(
        card: .example,
        isSelected: true,
        isInvalid: false,
        selectionColor: .yellow,
        selectionCount: 1
    ) { }
        .frame(width: 160, height: 220)
        .padding()
}

#Preview("Selected · Indigo · 3 picked") {
    SetCardView(
        card: .example,
        isSelected: true,
        isInvalid: false,
        selectionColor: .indigo,
        selectionCount: 3
    ) { }
        .frame(width: 160, height: 220)
        .padding()
}

#Preview("Selected · Indigo · 0 (no halo)") {
    SetCardView(
        card: .example,
        isSelected: true,
        isInvalid: false,
        selectionColor: .indigo,
        selectionCount: 0
    ) { }
        .frame(width: 160, height: 220)
        .padding()
}

struct ColorInitial: View {
    let color: CardColor
    @AppStorage("colorInitials") private var show = false
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiate

    var body: some View {
        if show || differentiate {
            Text(color.rawValue.prefix(1).uppercased())
                .font(.caption2.bold())
                .dynamicTypeSize(...DynamicTypeSize.large)
                .foregroundStyle(.primary)
                .padding(.leading, 8)
                .padding(.top, 5)
                .accessibilityHidden(true)
        }
    }
}
