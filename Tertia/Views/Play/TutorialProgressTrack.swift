//
//  TutorialProgressTrack.swift
//  Tertia
//
//  Created by Mark Martin on 5/18/26.
//

import SwiftUI

/// Thin horizontal progress track for the tutorial toolbar — replaces
/// the "n / 12" text with a quieter wayfinding signal. Animates fill
/// smoothly between puzzles.
struct TutorialProgressTrack: View {
    /// 0.0 ... 1.0 fill progress.
    let progress: Double

    private static let trackWidth: CGFloat = 200
    private static let trackHeight: CGFloat = 3

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule()
                .fill(Color.secondary.opacity(0.15))
                .frame(width: Self.trackWidth, height: Self.trackHeight)
            Capsule()
                .fill(GameMode.tutorial.accentColor)
                .frame(width: max(0, Self.trackWidth * progress), height: Self.trackHeight)
                .animation(.easeInOut(duration: 0.4), value: progress)
        }
        .accessibilityElement()
        .accessibilityLabel("Tutorial progress")
        .accessibilityValue("\(Int(progress * 100)) percent")
    }
}

#Preview {
    VStack(spacing: 16) {
        TutorialProgressTrack(progress: 0.0)
        TutorialProgressTrack(progress: 0.25)
        TutorialProgressTrack(progress: 0.5)
        TutorialProgressTrack(progress: 1.0)
    }
    .padding()
    .background(Color(red: 0.955, green: 0.940, blue: 0.910))
}
