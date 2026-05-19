//
//  VersusMatchHistoryView.swift
//  Tertia
//
//  Created by Mark Martin on 5/18/26.
//

import SwiftUI

/// Post-match list of every successful claim. Each row shows the claim
/// index, a tiny preview of the trio, and who claimed it. Tapping a row
/// pushes into `VersusClaimDetailView` where the player can see the full
/// 12-card board snapshot with the trio highlighted, and page prev/next
/// without backing out.
///
/// Designed to disarm the "wait, that was there?" moment by giving either
/// player a scannable index of every trio in the match plus the option to
/// dive into any of them.
struct VersusMatchHistoryView: View {
    let history: [VersusClaimEvent]
    let variant: VersusVariant
    /// Whether the local peer was the host of the match. Drives which side
    /// of each event's host/guest score columns reads as "you."
    let isHost: Bool
    let remoteDisplayName: String
    let onClose: () -> Void

    /// Convenience init that pulls primitives from a live `VersusGame`.
    /// The view operates on a snapshot of the history at presentation time
    /// — the match is over by the time this view is reached, so the
    /// snapshot stays correct for the session.
    init(game: VersusGame, onClose: @escaping () -> Void) {
        self.history = game.claimHistory
        self.variant = game.variant
        self.isHost = game.isHost
        self.remoteDisplayName = game.remoteDisplayName
        self.onClose = onClose
    }

    /// Designated init taking primitives. Lets previews and tests stand the
    /// view up without constructing a full `VersusGame` + `MatchSession`
    /// + transport stack.
    init(
        history: [VersusClaimEvent],
        variant: VersusVariant,
        isHost: Bool,
        remoteDisplayName: String,
        onClose: @escaping () -> Void
    ) {
        self.history = history
        self.variant = variant
        self.isHost = isHost
        self.remoteDisplayName = remoteDisplayName
        self.onClose = onClose
    }

    var body: some View {
        NavigationStack {
            Group {
                if history.isEmpty {
                    emptyState
                } else {
                    claimList
                }
            }
            .boardBackground()
            .navigationTitle("Match history")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close", action: onClose)
                }
            }
        }
    }

    // MARK: - Claim list

    private var claimList: some View {
        List {
            Section {
                ForEach(Array(history.enumerated()), id: \.element.id) { index, event in
                    NavigationLink {
                        VersusClaimDetailView(
                            history: history,
                            variant: variant,
                            isHost: isHost,
                            remoteDisplayName: remoteDisplayName,
                            startIndex: index
                        )
                    } label: {
                        ClaimRow(event: event, index: index)
                    }
                }
            } header: {
                summaryHeader
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
    }

    private var summaryHeader: some View {
        let totalClaims = history.count
        let trioWord = totalClaims == 1 ? "trio" : "trios"
        return Text("\(totalClaims) \(trioWord) claimed")
            .textCase(nil)
    }

    // MARK: - Empty state

    private var emptyState: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "tray")
                .font(.system(size: 44))
                .foregroundStyle(.tertiary)
            Text("No claims recorded")
                .font(.headline)
                .foregroundStyle(.secondary)
            Text("This match ended before either side claimed a trio.")
                .font(.subheadline)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 280)
            Spacer()
        }
        .padding(.horizontal, 24)
    }
}

// MARK: - Claim list row

private struct ClaimRow: View {
    let event: VersusClaimEvent
    let index: Int

    var body: some View {
        HStack(spacing: 14) {
            Text("\(index + 1)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .frame(width: 24, alignment: .leading)

            HStack(spacing: 4) {
                ForEach(event.trio) { card in
                    ClaimRowCardChip(card: card)
                }
            }

            Spacer(minLength: 8)

            Text(event.claimerIsLocal ? "You" : event.claimerDisplayName)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(event.claimerIsLocal ? GameMode.versus.accentColor : .primary)
                .lineLimit(1)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel)
    }

    private var accessibilityLabel: String {
        let claimerLabel = event.claimerIsLocal ? "You" : event.claimerDisplayName
        return "Claim \(index + 1), claimed by \(claimerLabel)"
    }
}

// MARK: - Mini card chip for list rows

/// Compact card thumbnail for the claim list row. Smaller than the verdict
/// card's mini thumbnails since each row shows three of them inline.
private struct ClaimRowCardChip: View {
    let card: SetCard

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        SetCardLayoutView(card: card, symbolSize: 9)
            .padding(2)
            .frame(width: 26, height: 34)
            .background(faceColor)
            .clipShape(.rect(cornerRadius: 4))
            .overlay {
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(hairlineColor, lineWidth: 0.5)
            }
            .shadow(color: .black.opacity(colorScheme == .dark ? 0.35 : 0.08), radius: 1, y: 0.5)
    }

    private var faceColor: Color {
        colorScheme == .dark
            ? Color(red: 0.165, green: 0.165, blue: 0.180)
            : Color(red: 1.000, green: 0.997, blue: 0.988)
    }

    private var hairlineColor: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.16)
            : Color.black.opacity(0.18)
    }
}

// MARK: - Previews

/// Builds a synthetic `VersusClaimEvent` for preview wiring. Snapshot is a
/// 12-card spread; `trio` references three by index so highlight rendering
/// has something to bind against.
private func previewEvent(
    claimerIsLocal: Bool,
    claimerName: String,
    trioIndices: [Int],
    hostScoreAfter: Int,
    guestScoreAfter: Int,
    hostTriosAfter: Int,
    guestTriosAfter: Int,
    secondsAfterMatchStart: TimeInterval = 0
) -> VersusClaimEvent {
    let board: [SetCard] = [
        SetCard(shape: .circle,   count: .one,   color: .red,   fill: .empty),
        SetCard(shape: .square,   count: .two,   color: .green, fill: .rightHalf),
        SetCard(shape: .triangle, count: .three, color: .blue,  fill: .filled),
        SetCard(shape: .circle,   count: .two,   color: .red,   fill: .rightHalf),
        SetCard(shape: .square,   count: .three, color: .green, fill: .filled),
        SetCard(shape: .triangle, count: .one,   color: .blue,  fill: .empty),
        SetCard(shape: .circle,   count: .three, color: .green, fill: .empty),
        SetCard(shape: .square,   count: .one,   color: .blue,  fill: .rightHalf),
        SetCard(shape: .triangle, count: .two,   color: .red,   fill: .filled),
        SetCard(shape: .circle,   count: .one,   color: .green, fill: .filled),
        SetCard(shape: .square,   count: .three, color: .blue,  fill: .rightHalf),
        SetCard(shape: .triangle, count: .two,   color: .blue,  fill: .empty)
    ]
    let claimerID: VersusPlayerID = claimerIsLocal ? "P-1" : "P-2"
    return VersusClaimEvent(
        id: UUID(),
        claimer: claimerID,
        claimerDisplayName: claimerName,
        claimerIsLocal: claimerIsLocal,
        boardSnapshot: board,
        trio: trioIndices.map { board[$0] },
        claimedAt: Date(timeIntervalSinceReferenceDate: secondsAfterMatchStart),
        hostScoreAfter: hostScoreAfter,
        guestScoreAfter: guestScoreAfter,
        hostTriosAfter: hostTriosAfter,
        guestTriosAfter: guestTriosAfter
    )
}

#Preview("First-to-10 — full match") {
    let history = [
        previewEvent(claimerIsLocal: true,  claimerName: "You",  trioIndices: [0, 1, 2],  hostScoreAfter: 2,  guestScoreAfter: 0,  hostTriosAfter: 1, guestTriosAfter: 0),
        previewEvent(claimerIsLocal: false, claimerName: "Kat",  trioIndices: [3, 4, 5],  hostScoreAfter: 2,  guestScoreAfter: 3,  hostTriosAfter: 1, guestTriosAfter: 1, secondsAfterMatchStart: 18),
        previewEvent(claimerIsLocal: true,  claimerName: "You",  trioIndices: [6, 7, 8],  hostScoreAfter: 5,  guestScoreAfter: 3,  hostTriosAfter: 2, guestTriosAfter: 1, secondsAfterMatchStart: 41),
        previewEvent(claimerIsLocal: false, claimerName: "Kat",  trioIndices: [9, 10, 11], hostScoreAfter: 5,  guestScoreAfter: 6,  hostTriosAfter: 2, guestTriosAfter: 2, secondsAfterMatchStart: 64),
        previewEvent(claimerIsLocal: true,  claimerName: "You",  trioIndices: [0, 4, 8],  hostScoreAfter: 7,  guestScoreAfter: 6,  hostTriosAfter: 3, guestTriosAfter: 2, secondsAfterMatchStart: 89),
        previewEvent(claimerIsLocal: false, claimerName: "Kat",  trioIndices: [1, 5, 9],  hostScoreAfter: 7,  guestScoreAfter: 9,  hostTriosAfter: 3, guestTriosAfter: 3, secondsAfterMatchStart: 112),
        previewEvent(claimerIsLocal: true,  claimerName: "You",  trioIndices: [2, 6, 10], hostScoreAfter: 10, guestScoreAfter: 9,  hostTriosAfter: 4, guestTriosAfter: 3, secondsAfterMatchStart: 135)
    ]
    VersusMatchHistoryView(
        history: history,
        variant: .firstTo10,
        isHost: true,
        remoteDisplayName: "Kat",
        onClose: {}
    )
}

#Preview("Normal — single claim") {
    VersusMatchHistoryView(
        history: [
            previewEvent(claimerIsLocal: true, claimerName: "You", trioIndices: [0, 1, 2], hostScoreAfter: 2, guestScoreAfter: 0, hostTriosAfter: 1, guestTriosAfter: 0)
        ],
        variant: .normal,
        isHost: true,
        remoteDisplayName: "Jordan",
        onClose: {}
    )
}

#Preview("Co-op — team trio list") {
    let history = [
        previewEvent(claimerIsLocal: true,  claimerName: "You", trioIndices: [0, 1, 2], hostScoreAfter: 2, guestScoreAfter: 2, hostTriosAfter: 1, guestTriosAfter: 0),
        previewEvent(claimerIsLocal: false, claimerName: "Sam", trioIndices: [3, 4, 5], hostScoreAfter: 5, guestScoreAfter: 5, hostTriosAfter: 1, guestTriosAfter: 1, secondsAfterMatchStart: 14),
        previewEvent(claimerIsLocal: true,  claimerName: "You", trioIndices: [6, 7, 8], hostScoreAfter: 8, guestScoreAfter: 8, hostTriosAfter: 2, guestTriosAfter: 1, secondsAfterMatchStart: 31)
    ]
    VersusMatchHistoryView(
        history: history,
        variant: .coop,
        isHost: true,
        remoteDisplayName: "Sam",
        onClose: {}
    )
}

#Preview("Empty state") {
    VersusMatchHistoryView(
        history: [],
        variant: .firstTo10,
        isHost: true,
        remoteDisplayName: "Kat",
        onClose: {}
    )
}
