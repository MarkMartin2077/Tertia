import SwiftUI

/// Build a description one attribute at a time, then locate it on the board.
struct PredictCardView: View {
    let controller: TutorialController
    let trio: [SetCard]
    @State private var correction: String?
    @AccessibilityFocusState private var questionFocused: Bool
    @Environment(FeedbackService.self) private var feedback
    @Environment(TutorialAnalytics.self) private var analytics

    private var fields: [CardAttribute] { [.shape, .count, .color, .fill] }

    var body: some View {
        if trio.count == 3, fields.indices.contains(controller.predictionStep) {
            let field = fields[controller.predictionStep]
            let answer = field.value(in: trio[2])
            Text("If a pair matches, keep that value. If it differs, use the one value left.")
            HStack(spacing: 10) {
                ExampleCard(card: trio[0], symbolSize: 26)
                ExampleCard(card: trio[1], symbolSize: 26)
                PartialCard(card: trio[2], known: fields.prefix(controller.predictionStep))
            }
            Text("Which \(field.label) completes the trio?")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($questionFocused)
                .task(id: controller.predictionStep) {
                    try? await Task.sleep(for: .milliseconds(400))
                    questionFocused = true
                }
            if let correction {
                Text(correction)
                    .font(.subheadline.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(choices(field), id: \.self) { choice in
                Button {
                    if choice == answer {
                        feedback.cardTap()
                        correction = nil
                        controller.advancePrediction()
                    } else {
                        feedback.invalidSet()
                        controller.recordMistake()
                        analytics.puzzleWrong(6, attemptNumber: controller.wrongAttempts)
                        let first = field.value(in: trio[0])
                        let second = field.value(in: trio[1])
                        let message = first == second
                            ? "Both cards use \(first). Pick \(answer) again."
                            : "The pair uses \(first) and \(second). That leaves \(answer)."
                        correction = message
                        AccessibilityNotification.Announcement(message).post()
                    }
                } label: {
                    Text(choice.capitalized)
                        .frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.bordered)
            }
        }
    }

    private func choices(_ field: CardAttribute) -> [String] {
        switch field {
        case .shape: CardShape.allCases.map(\.displayName)
        case .count: CardCount.allCases.map(\.displayName)
        case .color: CardColor.allCases.map(\.displayName)
        case .fill: CardFill.allCases.map(\.displayName)
        }
    }
}

/// The third card, filled in as each attribute is worked out. Unknown
/// attributes stay neutral so the outline never gives an answer away.
private struct PartialCard: View {
    let card: SetCard
    let known: ArraySlice<CardAttribute>

    private var draft: SetCard {
        SetCard(shape: card.shape,
                count: known.contains(.count) ? card.count : .one,
                color: card.color,
                fill: known.contains(.fill) ? card.fill : .empty)
    }

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if known.contains(.shape) {
                    SetCardLayoutView(card: draft, symbolSize: 26)
                        .grayscale(known.contains(.color) ? 0 : 1)
                        .opacity(known.contains(.color) ? 1 : 0.5)
                } else {
                    Image(systemName: "questionmark")
                        .font(.title2.bold())
                        .foregroundStyle(.indigo)
                }
            }
            .background(.indigo.opacity(0.09), in: .rect(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(.indigo, style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Third card")
            .accessibilityValue(known.isEmpty
                                ? "Unknown"
                                : known.map { $0.value(in: card) }.formatted(.list(type: .and)))
    }
}
