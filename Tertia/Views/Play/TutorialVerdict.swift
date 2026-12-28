import SwiftUI

/// Each attribute has exactly three possible values. A matching pair needs
/// the same value again. A differing pair needs the only remaining value.
nonisolated struct TutorialPair {
    let first: SetCard
    let second: SetCard

    var requiredCard: SetCard {
        func needed<T: CaseIterable & Equatable>(_ a: T, _ b: T) -> T {
            if a == b { return a }
            return T.allCases.first { $0 != a && $0 != b } ?? a
        }
        return SetCard(shape: needed(first.shape, second.shape),
                       count: needed(first.count, second.count),
                       color: needed(first.color, second.color),
                       fill: needed(first.fill, second.fill))
    }
}

struct TutorialVerdict: View {
    let cards: [SetCard]
    let explanation: SetExplanation
    let takeaway: String?
    let isFinal: Bool
    let onContinue: () -> Void
    let onHint: (() -> Void)?
    @State private var showingWhy = false
    @AccessibilityFocusState private var focused: Bool

    private var title: String {
        if explanation.isSet {
            return explanation.allDifferentCount == 4 ? "All four attributes differ!" : "You found a trio!"
        }
        let failed = explanation.failingAttributes.map(\.label)
        return "Check " + failed.formatted(.list(type: .and))
    }

    private var detail: String {
        if !explanation.isSet {
            guard let first = explanation.failingAttributes.first else { return "" }
            let values = cards.map { first.value(in: $0) }.formatted(.list(type: .and))
            return "You picked \(values). For \(first.label), all three must match or all three must differ."
        }
        let same = explanation.analyses.filter { $0.outcome == .allSame }.map(\.attribute.label)
        let different = explanation.analyses.filter { $0.outcome == .allDifferent }.map(\.attribute.label)
        if same.isEmpty { return "Every card has a different shape, count, color and fill." }
        let matches = same.formatted(.list(type: .and))
        let changes = different.formatted(.list(type: .and))
        return "All three share the same \(matches). Each has a different \(changes)."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                Label(title, systemImage: explanation.isSet ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                    .font(.headline)
                    .labelStyle(.titleAndIcon)
                Text(detail).font(.subheadline)
                if let takeaway {
                    Divider().padding(.vertical, 4)
                    Text(LocalizedStringKey(takeaway)).font(.subheadline)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            .accessibilityFocused($focused)

            Button(action: onContinue) {
                Text(explanation.isSet ? (isFinal ? "Finish" : "Next") : "Try Again")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            if !explanation.isSet {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 16) { helpButtons }.fixedSize(horizontal: true, vertical: false)
                    VStack(spacing: 0) { helpButtons }
                }
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: .rect(cornerRadius: 18))
        .task {
            try? await Task.sleep(for: .milliseconds(400))
            focused = true
        }
        .sheet(isPresented: $showingWhy) {
            if cards.count == 3 {
                PairWalkthrough(pair: TutorialPair(first: cards[0], second: cards[1]), choice: cards[2])
            }
        }
    }

    @ViewBuilder private var helpButtons: some View {
        if let onHint { Button("Give Me a Hint", action: onHint).frame(minHeight: 44) }
        Button("Show Me Why") { showingWhy = true }.frame(minHeight: 44)
    }
}

/// Explore corrections on a copy so the player can still compare their pick
/// against the original board after dismissing this explanation.
private struct PairWalkthrough: View {
    let pair: TutorialPair
    let choice: SetCard
    @State private var fixed: Set<CardAttribute> = []
    @Environment(\.dismiss) private var dismiss

    private var preview: SetCard {
        var card = choice
        let target = pair.requiredCard
        if fixed.contains(.shape) { card.shape = target.shape }
        if fixed.contains(.color) { card.color = target.color }
        if fixed.contains(.count) { card.count = target.count }
        if fixed.contains(.fill) { card.fill = target.fill }
        return card
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Keep the first two cards. If an attribute matches, repeat it. If it differs, use the remaining value.")
                    HStack(spacing: 8) {
                        ExampleCard(card: pair.first)
                        ExampleCard(card: pair.second)
                        ExampleCard(card: preview)
                            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(.indigo, lineWidth: 3) }
                    }
                    let issues = explain([pair.first, pair.second, preview]).failingAttributes
                    if issues.isEmpty {
                        Label("That would work!", systemImage: "checkmark.circle.fill")
                            .font(.headline)
                        Text("If that third card isn’t on the board, start with a different pair.")
                        Button("Reset Example") { fixed.removeAll() }
                            .buttonStyle(.bordered)
                    } else {
                        Text("Change the third card").font(.headline)
                        ForEach(issues) { attribute in
                            let start = attribute.value(in: pair.first)
                            let end = attribute.value(in: pair.second)
                            let target = attribute.value(in: pair.requiredCard)
                            VStack(alignment: .leading, spacing: 8) {
                                Text(start == end
                                     ? "Both cards use \(start). The third needs \(target) too."
                                     : "The first two use \(start) and \(end). That leaves \(target).")
                                Button("Set \(attribute.label) to \(target)") { fixed.insert(attribute) }
                                    .buttonStyle(.bordered)
                                    .controlSize(.large)
                            }
                        }
                    }
                }
                .padding()
                .frame(maxWidth: 480, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .boardBackground()
            .navigationTitle("Build the third card")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

extension CardAttribute {
    func value(in card: SetCard) -> String {
        switch self {
        case .shape: card.shape.displayName
        case .color: card.color.displayName
        case .count: card.count.displayName
        case .fill: card.fill.displayName
        }
    }
}
