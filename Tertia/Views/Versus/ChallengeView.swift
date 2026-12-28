import SwiftUI

/// A portable, unranked one-minute game. Only the starting deck and score travel.
nonisolated struct FriendChallenge: Identifiable, Equatable {
    let seed: UInt64
    let target: Int?
    var id: UInt64 { seed }
    var code: String { "T1-\(String(seed, radix: 36, uppercase: true))-\(target ?? 0)" }

    var invitation: String {
        "Can you beat my \(target ?? 0) points in Tertia? Open Play → Challenge and paste this code\n\(code)"
    }

    init(seed: UInt64, target: Int? = nil) {
        self.seed = seed
        self.target = target
    }

    init?(message: String) {
        guard let raw = message.split(whereSeparator: { $0.isWhitespace })
            .map({ $0.trimmingCharacters(in: .punctuationCharacters) })
            .first(where: { $0.uppercased().hasPrefix("T1-") }) else { return nil }
        let parts = raw.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3, let seed = UInt64(parts[1], radix: 36), seed > 0,
              let target = Int(parts[2]), (0...324).contains(target) else { return nil }
        self.init(seed: seed, target: target)
    }
}

struct ChallengeView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("friend.lastResult") private var lastResult = ""
    @State private var input = ""
    @State private var round: FriendChallenge?
    @State private var comparison: String?
    @FocusState private var editing: Bool

    private var received: FriendChallenge? { FriendChallenge(message: input) }

    var body: some View {
        NavigationStack {
            Form {
                if let result = FriendChallenge(message: lastResult), let points = result.target {
                    Section("Your last result") {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("\(points) points").font(.title.bold())
                            if let comparison { Text(comparison).foregroundStyle(.secondary) }
                            Text(result.code).font(.body.monospaced()).textSelection(.enabled)
                        }
                        ShareLink(item: result.invitation) {
                            Label("Share Challenge", systemImage: "square.and.arrow.up")
                        }
                        Button("Replay Deck") { round = result }
                    }
                }
                Section {
                    Button("Play a New Deck", systemImage: "timer") {
                        round = FriendChallenge(seed: .random(in: 1...2_176_782_335))
                    }
                } header: {
                    Text("One minute")
                } footer: {
                    Text("Play a round, then share your score and deck. Friends can play later with the same starting cards and time bonuses. These friendly games are unranked.")
                }
                Section {
                    TextField("Paste a code or invitation", text: $input, axis: .vertical)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .focused($editing)
                    if let received {
                        Button("Beat \(received.target ?? 0) points") {
                            editing = false
                            round = received
                        }
                    } else if !input.isEmpty {
                        Text("Enter the full code, including T1 and both dashes.")
                            .foregroundStyle(.secondary)
                    }
                } header: { Text("Join a friend") }
            }
            .boardBackground()
            .navigationTitle("Friend Challenge")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
            .fullScreenCover(item: $round) { challenge in
                GameView(mode: .timeAttack, duration: 60, seed: challenge.seed, onComplete: { game in
                    let points = game.score
                    lastResult = FriendChallenge(seed: challenge.seed, target: points).code
                    comparison = challenge.target.map { target in
                        if points == target { return "You tied the target" }
                        return points > target ? "\(points - target) above target" : "\(target - points) below target"
                    }
                }, onExit: { round = nil })
            }
        }
    }
}
