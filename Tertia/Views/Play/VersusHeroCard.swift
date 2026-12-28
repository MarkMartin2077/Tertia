import SwiftUI

struct VersusHeroCard: View {
    let wins: Int
    let losses: Int
    let onChooseMode: () -> Void
    let onLocal: () -> Void
    let onChallenge: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            row("Versus", "person.2.fill",
                wins + losses == 0 ? "Invite a friend with Game Center" : "\(wins) wins · \(losses) losses",
                action: onChooseMode)
                .accessibilityIdentifier("versusChooseModeButton")
            Divider()
            row("Local Play", "play.fill", "Pass and play or face the computer", action: onLocal)
            Divider()
            row("Challenge", "paperplane.fill", "Share a deck and race at your own pace", action: onChallenge)
        }
        .padding(.horizontal, 16)
        .background(.background, in: .rect(cornerRadius: 18))
    }

    private func row(_ title: String, _ icon: String, _ detail: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon).frame(width: 24).foregroundStyle(.indigo)
                VStack(alignment: .leading) {
                    Text(title).font(.headline)
                    Text(detail).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
            }
            .multilineTextAlignment(.leading)
            .padding(.vertical, 14)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
