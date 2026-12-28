import SwiftUI

enum BoardTheme: String, CaseIterable, Identifiable {
    case paper, lagoon, orchard, dusk
    var id: String { rawValue }
    var goal: Int {
        switch self {
        case .paper: 0
        case .lagoon: 1
        case .orchard: 50
        case .dusk: 250
        }
    }

    var accent: Color {
        switch self {
        case .paper: .brown
        case .lagoon: .teal
        case .orchard: .green
        case .dusk: .purple
        }
    }
}

struct BoardPicker: View {
    @AppStorage(Mastery.key) private var data = Data()
    @AppStorage("boardTheme") private var selection = BoardTheme.paper

    var body: some View {
        let trios = Mastery.load(data).trios
        Picker("Board", selection: $selection) {
            ForEach(BoardTheme.allCases) { theme in
                let locked = theme.goal > trios
                Text(locked ? "\(theme.rawValue.capitalized) · \(theme.goal) trios" : theme.rawValue.capitalized)
                    .tag(theme)
                    .disabled(locked)
            }
        }
        if let reward = BoardTheme.allCases.first(where: { $0.goal > trios }) {
            Text("Finish solo rounds to unlock \(reward.rawValue.capitalized). \(trios) of \(reward.goal) trios found.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

private struct BoardBackgroundModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("boardTheme") private var selection = BoardTheme.paper

    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background {
                ZStack {
                    tint
                    if selection != .paper {
                        LinearGradient(
                            colors: [selection.accent.opacity(0.24), selection.accent.opacity(0.06)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    }
                }
                .ignoresSafeArea()
            }
    }

    private var tint: Color {
        colorScheme == .dark
            ? Color(red: 0.075, green: 0.075, blue: 0.090)
            : Color(red: 0.955, green: 0.940, blue: 0.910)
    }
}

extension View {
    func boardBackground() -> some View {
        modifier(BoardBackgroundModifier())
    }
}
