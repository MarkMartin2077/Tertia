import SwiftUI

struct TutorialCompletionSheet: View {
    let firstTryCount: Int
    let onPlayNormal: () -> Void
    let onPractice: () -> Void
    let onBackToMenu: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Image(systemName: "trophy.fill")
                    .font(.largeTitle)
                    .foregroundStyle(.indigo)
                    .accessibilityHidden(true)
                VStack(spacing: 8) {
                    Text("Tutorial complete!")
                        .font(.largeTitle.bold())
                    Text("Trio Scholar badge earned")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                VStack(spacing: 14) {
                    LabeledContent("Puzzles solved", value: TutorialPuzzles.count.formatted())
                    LabeledContent("On the first try", value: firstTryCount.formatted())
                    Divider()
                    let ratio = Double(firstTryCount) / Double(TutorialPuzzles.count)
                    LabeledContent("First-try accuracy", value: ratio.formatted(.percent.precision(.fractionLength(0))))
                        .font(.headline)
                }
                .monospacedDigit()
                .padding()
                .background(.background, in: .rect(cornerRadius: 18))
                VStack(spacing: 12) {
                    Button(action: onPlayNormal) {
                        Text("Play Classic").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    Button(action: onPractice) {
                        Text("Continue Practicing").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    Button("Back to Menu", action: onBackToMenu)
                }
                .controlSize(.large)
            }
            .padding(24)
            .frame(maxWidth: 540)
            .frame(maxWidth: .infinity)
        }
        .boardBackground()
        .tint(.indigo)
    }
}
