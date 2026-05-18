//
//  CardPressStyle.swift
//  Tertia
//
//  Created by Mark Martin on 5/18/26.
//

import SwiftUI

/// Custom `ButtonStyle` for `SetCardView`. Drives a subtle scale-down on
/// press (96%) with a snappy spring snap-back. Preserves all `Button`
/// accessibility (VoiceOver, Switch Control, Full Keyboard Access) —
/// switching to custom gestures would lose all of these.
///
/// `reduceMotion` disables the scale when the system accessibility flag
/// is on; caller reads `@Environment(\.accessibilityReduceMotion)` and
/// passes the value through.
struct CardPressStyle: ButtonStyle {
    var reduceMotion: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(scale(for: configuration))
            .animation(
                .spring(response: 0.28, dampingFraction: 0.72),
                value: configuration.isPressed
            )
    }

    private func scale(for configuration: Configuration) -> CGFloat {
        guard !reduceMotion, configuration.isPressed else { return 1.0 }
        return 0.96
    }
}
