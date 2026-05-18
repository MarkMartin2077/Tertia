//
//  TutorialReadyMoment.swift
//  Tertia
//
//  Created by Mark Martin on 5/18/26.
//

import SwiftUI

/// Brief typographic beat shown between capstone solve and completion
/// sheet. Same display-rounded tone as the capstone "TRIO" celebration
/// so the moment carries one consistent voice through to the handoff.
struct TutorialReadyMoment: View {
    var body: some View {
        Text("ready.")
            .font(.system(size: 84, weight: .heavy, design: .rounded))
            .foregroundStyle(GameMode.tutorial.accentColor)
            .tracking(2)
            .shadow(color: GameMode.tutorial.accentColor.opacity(0.25), radius: 18, y: 4)
            .accessibilityLabel("Ready")
    }
}

#Preview {
    TutorialReadyMoment()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0.955, green: 0.940, blue: 0.910))
}
