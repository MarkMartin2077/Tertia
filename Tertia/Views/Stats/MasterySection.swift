import SwiftUI

struct MasterySection: View {
    @AppStorage(Mastery.key) private var data = Data()

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            summary(at: context.date)
        }
    }

    private func summary(at date: Date) -> some View {
        var progress = Mastery.load(data)
        progress.startWeekIfNeeded(date)
        let earned = progress.badges.filter(\.earned).count
        return VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "This Week", color: .indigo, systemImage: "trophy.fill")
            CardPair {
                ChartCard {
                    VStack(alignment: .leading, spacing: 16) {
                        goal("Trios found", progress.weeklyTrios, 50)
                        goal("Hint-free rounds", progress.weeklyClean, 3)
                        Text("Practice rounds don’t count as hint-free.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Divider()
                        NavigationLink {
                            TrophyCase(progress: progress)
                        } label: {
                            HStack {
                                Text("Achievements")
                                Spacer()
                                Text("\(earned) of \(progress.badges.count)")
                                    .foregroundStyle(.secondary)
                                Image(systemName: "chevron.right")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .accessibilityHidden(true)
                            }
                            .font(.subheadline.weight(.medium))
                            .frame(minHeight: 28)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                }
                if let focus = progress.focus {
                    let count = progress.failures[focus.rawValue, default: 0]
                    ChartCard {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Watch the \(focus.label.lowercased())")
                                .font(.headline)
                            Text("It didn’t fit in \(count) of your ^[\(progress.wrong) wrong pick](inflect: true).")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            NavigationLink("Practice \(focus.label)") {
                                AttributeDrill(attribute: focus)
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                }
            }
        }
        .tint(.indigo)
    }

    private func goal(_ title: String, _ count: Int, _ target: Int) -> some View {
        ProgressView(value: Double(min(count, target)), total: Double(target)) {
            HStack {
                Text(title)
                Spacer()
                if count >= target {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.indigo)
                        .accessibilityLabel("Goal reached")
                }
                Text("\(count) of \(target)")
                    .foregroundStyle(.secondary)
            }
            .font(.subheadline.weight(.medium))
            .monospacedDigit()
        }
    }
}

private struct TrophyCase: View {
    let progress: Mastery

    var body: some View {
        List {
            Section {
                LabeledContent("Total trios", value: progress.trios.formatted())
                LabeledContent("Longest chain", value: progress.peakRun.formatted())
            } footer: {
                Text("Total trios counts your finished solo rounds and the trios you find in online Versus. Local Play, the Daily Archive and challenges don’t count.")
            }
            Section("Badges") {
                ForEach(progress.badges) { badge in
                    HStack {
                        Image(systemName: badge.earned ? "trophy.fill" : "lock.fill")
                            .foregroundStyle(badge.earned ? Color.orange : Color.secondary)
                            .frame(width: 32)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading) {
                            Text(badge.id).font(.headline)
                            Text(badge.goal).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityValue(badge.earned ? "Earned" : "Locked")
                }
            }
            Section("Board rewards") {
                BoardPicker()
            }
        }
        .boardBackground()
        .navigationTitle("Achievements")
    }
}

/// Other attributes are all different so a wrong answer has exactly one cause.
struct DrillQuestion {
    let cards: [SetCard]

    init(_ attribute: CardAttribute, valid: Bool = .random()) {
        func values<T>(_ options: [T], _ field: CardAttribute) -> [T] {
            let ordered = options.shuffled()
            guard field == attribute else { return ordered }
            if !valid { return [ordered[0], ordered[0], ordered[1]].shuffled() }
            return Bool.random() ? ordered : Array(repeating: ordered[0], count: 3)
        }
        let shapes = values(CardShape.allCases, .shape)
        let colors = values(CardColor.allCases, .color)
        let fills = values(CardFill.allCases, .fill)
        let counts = values(CardCount.allCases, .count)
        cards = (0..<3).map { i in
            SetCard(shape: shapes[i], count: counts[i], color: colors[i], fill: fills[i])
        }
    }
}

private struct AttributeDrill: View {
    let attribute: CardAttribute
    @State private var question: DrillQuestion
    @State private var guess: Bool?
    @State private var number = 1
    @State private var correct = 0
    @Environment(\.dismiss) private var dismiss

    init(attribute: CardAttribute) {
        self.attribute = attribute
        _question = State(initialValue: DrillQuestion(attribute))
    }

    var body: some View {
        let answer = explain(question.cards).isSet
        ScrollView {
            VStack(spacing: 20) {
                Text("Question \(number) of 5").foregroundStyle(.secondary)
                Text("Do these form a trio?").font(.title2.bold())
                Text("Check \(attribute.label). The other three attributes are all different.")
                HStack {
                    ForEach(question.cards) { card in ExampleCard(card: card, symbolSize: 24) }
                }
                if let guess {
                    Text(guess == answer ? "Correct" : "Try this rule")
                        .font(.headline)
                    Text(answer ? "The values are all the same or all different." : "Two values match and one differs, so this is not a trio.")
                    if number == 5 {
                        Text("\(correct) of 5 correct").font(.title2.bold())
                        Button("Done") { dismiss() }
                    } else {
                        Button("Next") {
                            number += 1
                            question = DrillQuestion(attribute)
                            self.guess = nil
                        }
                    }
                } else {
                    HStack {
                        Button("Trio") { respond(true, answer) }
                        Button("No trio") { respond(false, answer) }
                    }
                }
            }
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
            .multilineTextAlignment(.center)
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding()
        }
        .boardBackground()
        .navigationTitle("Practice \(attribute.label)")
    }

    private func respond(_ value: Bool, _ answer: Bool) {
        guard guess == nil else { return }
        if value == answer { correct += 1 }
        guess = value
    }
}
