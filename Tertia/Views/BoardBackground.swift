import SwiftUI

enum BoardTheme: String, CaseIterable, Identifiable {
    case paper, lagoon, orchard, dusk
    var id: String { rawValue }
    var name: String { rawValue.capitalized }

    /// Falls back to Paper while this board is still locked.
    func unlocked(with trios: Int) -> BoardTheme {
        goal <= trios ? self : .paper
    }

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
        // Locked boards are left out because a picker ignores `.disabled` on its options.
        Picker("Board", selection: Binding(
            get: { selection.unlocked(with: trios) },
            set: { selection = $0 }
        )) {
            ForEach(BoardTheme.allCases.filter { $0.goal <= trios }) { theme in
                Text(theme.name).tag(theme)
            }
        }
        let locked = BoardTheme.allCases.filter { $0.goal > trios }
        if !locked.isEmpty {
            let goals = locked.map { "\($0.name) at \($0.goal)" }.formatted(.list(type: .and))
            Text("Find trios in solo rounds or online Versus to unlock \(goals). You’ve found \(trios).")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

private struct BoardBackgroundModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("boardTheme") private var selection = BoardTheme.paper
    @AppStorage(Mastery.key) private var progress = Data()

    func body(content: Content) -> some View {
        let theme = selection.unlocked(with: Mastery.load(progress).trios)
        content
            .scrollContentBackground(.hidden)
            .background {
                ZStack {
                    tint
                    if theme != .paper {
                        LinearGradient(
                            colors: [theme.accent.opacity(0.24), theme.accent.opacity(0.06)],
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
