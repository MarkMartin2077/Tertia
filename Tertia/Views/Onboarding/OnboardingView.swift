import SwiftUI

struct OnboardingView: View {
    let onStart: (GameMode?) -> Void
    @State private var independent = false
    @State private var selected: Set<UUID> = []
    @State private var solved = false

    private static let first = [CardColor.red, .green, .blue].map {
        SetCard(shape: .circle, count: .one, color: $0, fill: .filled)
    }
    private static let second = [
        SetCard(shape: .square, count: .one, color: .green, fill: .empty),
        SetCard(shape: .circle, count: .two, color: .red, fill: .filled),
        SetCard(shape: .triangle, count: .three, color: .blue, fill: .empty),
        SetCard(shape: .square, count: .one, color: .blue, fill: .filled),
        SetCard(shape: .circle, count: .two, color: .red, fill: .empty),
        SetCard(shape: .triangle, count: .one, color: .green, fill: .empty)
    ]

    private var cards: [SetCard] { independent ? Self.second : Self.first }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text(independent ? "Find a trio" : "Your first trio")
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    Text(independent
                         ? "Check shape, color, count and fill separately. Each must be all the same or all different."
                         : "Tap all three cards. Each shows one solid circle, and every color is different.")
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 10) {
                        ForEach(cards.enumerated(), id: \.element.id) { index, card in
                            let active = selected.contains(card.id)
                            Button {
                                select(card)
                            } label: {
                                ExampleCard(card: card)
                                    .overlay {
                                        if active {
                                            RoundedRectangle(cornerRadius: 12)
                                                .strokeBorder(solved ? Color.green : Color.indigo, lineWidth: 4)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("lessonCard-\(index)")
                            .accessibilityAddTraits(active ? .isSelected : [])
                        }
                    }
                    .sensoryFeedback(.success, trigger: solved) { _, completed in completed }
                    Text(feedback)
                        .font(.headline)
                        .onChange(of: selected) { _, picks in
                            if picks.count == 3 { AccessibilityNotification.Announcement(feedback).post() }
                        }
                    if solved {
                        actions
                    }
                }
                .padding(22)
                .frame(maxWidth: 500)
                .frame(maxWidth: .infinity)
            }
            .boardBackground()
            .navigationTitle("Tertia")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Skip") { onStart(nil) }
                }
            }
        }
        .tint(.indigo)
    }

    private var feedback: String {
        if solved {
            return independent
                ? "You found it! Three different shapes, colors and counts, all with the same fill."
                : "That’s a trio! Two red cards and one blue would fail the color check."
        }
        if selected.count == 3 {
            let failed = explain(cards.filter { selected.contains($0.id) }).failingAttributes
            let names = failed.map(\.label).formatted(.list(type: .and))
            return "Check \(names). Two match and one differs. Tap a selected card to swap it."
        }
        return "\(selected.count) of 3 selected"
    }

    @ViewBuilder private var actions: some View {
        if independent {
            Button { onStart(.normal) } label: {
                Text("Play Classic").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            Button("Practice with feedback") { onStart(.practice) }
                .buttonStyle(.bordered)
            Button("More lessons") { onStart(.tutorial) }
                .buttonStyle(.bordered)
        } else {
            Button {
                selected.removeAll()
                solved = false
                independent = true
            } label: {
                Text("Try on Your Own").frame(maxWidth: .infinity)
            }
            .controlSize(.large)
            .buttonStyle(.borderedProminent)
        }
    }

    private func select(_ card: SetCard) {
        guard !solved else { return }
        if selected.remove(card.id) != nil { return }
        if selected.count == 3 { selected.removeAll() }
        selected.insert(card.id)
        if selected.count == 3 {
            solved = explain(cards.filter { selected.contains($0.id) }).isSet
        }
    }
}
