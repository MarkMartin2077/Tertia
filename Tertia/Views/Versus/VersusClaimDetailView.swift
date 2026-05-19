//
//  VersusClaimDetailView.swift
//  Tertia
//
//  Created by Mark Martin on 5/18/26.
//

import SwiftUI

/// Drilled-in detail for a single claim in the match history. Shows the
/// 12-card board exactly as it stood at the moment of the claim with the
/// claimed trio highlighted and other cards dimmed. Prev/next page through
/// the full history so the player doesn't have to back out to the list to
/// scroll between claims.
///
/// Pushed from `VersusMatchHistoryView` via a `NavigationLink`. The system
/// back button returns to the list; a swipe-down on the parent sheet
/// closes the whole history flow.
struct VersusClaimDetailView: View {
    let history: [VersusClaimEvent]
    let variant: VersusVariant
    /// Whether the local peer was the host. Drives which side of each
    /// event's host/guest score columns reads as "you."
    let isHost: Bool
    let remoteDisplayName: String

    @State private var currentIndex: Int

    private let cardSpacing: CGFloat = 6

    init(
        history: [VersusClaimEvent],
        variant: VersusVariant,
        isHost: Bool,
        remoteDisplayName: String,
        startIndex: Int
    ) {
        self.history = history
        self.variant = variant
        self.isHost = isHost
        self.remoteDisplayName = remoteDisplayName
        self._currentIndex = State(initialValue: startIndex)
    }

    var body: some View {
        VStack(spacing: 0) {
            stageHeader
            boardArea
            navigationControls
        }
        .boardBackground()
        .navigationTitle("Claim \(currentIndex + 1)")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Stage header

    private var stageHeader: some View {
        let event = currentEvent
        return VStack(spacing: 6) {
            Text("Claim \(currentIndex + 1) of \(history.count)")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
            Text(claimerLine(for: event))
                .font(.title3.weight(.semibold))
                .foregroundStyle(claimerColor(for: event))
            scoreRow(for: event)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
    }

    private func claimerLine(for event: VersusClaimEvent) -> String {
        event.claimerIsLocal ? "You claimed" : "\(event.claimerDisplayName) claimed"
    }

    private func claimerColor(for event: VersusClaimEvent) -> Color {
        event.claimerIsLocal ? GameMode.versus.accentColor : .primary
    }

    @ViewBuilder
    private func scoreRow(for event: VersusClaimEvent) -> some View {
        if variant == .coop {
            // Co-op: scores are shared. Single line.
            Text("Team trios: \(event.hostTriosAfter + event.guestTriosAfter)")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        } else {
            // Competitive: per-player score. Local player labeled "You".
            HStack(spacing: 12) {
                Text("\(localLabel): \(localScoreAfter(in: event))")
                    .foregroundStyle(.primary)
                Text("·")
                    .foregroundStyle(.tertiary)
                Text("\(remoteDisplayName): \(remoteScoreAfter(in: event))")
                    .foregroundStyle(.secondary)
            }
            .font(.footnote.weight(.medium))
            .monospacedDigit()
        }
    }

    private var localLabel: String { "You" }

    private func localScoreAfter(in event: VersusClaimEvent) -> Int {
        isHost ? event.hostScoreAfter : event.guestScoreAfter
    }

    private func remoteScoreAfter(in event: VersusClaimEvent) -> Int {
        isHost ? event.guestScoreAfter : event.hostScoreAfter
    }

    // MARK: - Board

    private var boardArea: some View {
        let event = currentEvent
        let trioIDs = Set(event.trio.map(\.id))
        return GeometryReader { geometry in
            let cards = event.boardSnapshot
            let columns = 3
            let rows = Int(ceil(Double(cards.count) / Double(columns)))
            let totalSpacing = CGFloat(rows - 1) * cardSpacing
            let cellHeight = max(0, (geometry.size.height - totalSpacing) / CGFloat(rows))
            let gridColumns = Array(
                repeating: GridItem(.flexible(), spacing: cardSpacing),
                count: columns
            )

            LazyVGrid(columns: gridColumns, spacing: cardSpacing) {
                ForEach(cards) { card in
                    let isInTrio = trioIDs.contains(card.id)
                    SetCardView(
                        card: card,
                        isSelected: false,
                        isInvalid: false,
                        pulsingAttributes: [],
                        pulseToken: 0,
                        verdictOutlineColor: isInTrio ? .green : nil
                    ) {
                        // Review-only — taps are no-ops; the whole view
                        // is non-interactive at the card level.
                    }
                    .frame(height: cellHeight)
                    .opacity(isInTrio ? 1.0 : 0.4)
                    .blur(radius: isInTrio ? 0 : 0.5)
                    .allowsHitTesting(false)
                }
            }
            .padding(.horizontal, 16)
        }
        .padding(.vertical, 16)
        .animation(.easeInOut(duration: 0.25), value: currentIndex)
    }

    // MARK: - Navigation controls

    private var navigationControls: some View {
        HStack(spacing: 16) {
            Button {
                jump(by: -1)
            } label: {
                Label("Previous", systemImage: "chevron.left")
                    .labelStyle(.iconOnly)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .disabled(currentIndex == 0)

            Text("\(currentIndex + 1) / \(history.count)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .frame(minWidth: 72)

            Button {
                jump(by: 1)
            } label: {
                Label("Next", systemImage: "chevron.right")
                    .labelStyle(.iconOnly)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .disabled(currentIndex >= history.count - 1)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 16)
        .gesture(
            DragGesture(minimumDistance: 30)
                .onEnded { value in
                    if value.translation.width < -30 { jump(by: 1) }
                    else if value.translation.width > 30 { jump(by: -1) }
                }
        )
    }

    // MARK: - Helpers

    private var currentEvent: VersusClaimEvent {
        history[currentIndex]
    }

    private func jump(by delta: Int) {
        let next = currentIndex + delta
        guard history.indices.contains(next) else { return }
        withAnimation(.easeInOut(duration: 0.2)) {
            currentIndex = next
        }
    }
}

// MARK: - Previews

/// Builds a synthetic `VersusClaimEvent` for preview wiring. Duplicated from
/// `VersusMatchHistoryView.swift` to keep this file self-contained — same
/// pattern as `MiniCardThumbnail`/`ClaimRowCardChip` being file-private
/// inside their respective view files.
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

private let previewHistory: [VersusClaimEvent] = [
    previewEvent(claimerIsLocal: true,  claimerName: "You", trioIndices: [0, 1, 2],  hostScoreAfter: 2,  guestScoreAfter: 0,  hostTriosAfter: 1, guestTriosAfter: 0),
    previewEvent(claimerIsLocal: false, claimerName: "Kat", trioIndices: [3, 4, 5],  hostScoreAfter: 2,  guestScoreAfter: 3,  hostTriosAfter: 1, guestTriosAfter: 1, secondsAfterMatchStart: 18),
    previewEvent(claimerIsLocal: true,  claimerName: "You", trioIndices: [6, 7, 8],  hostScoreAfter: 5,  guestScoreAfter: 3,  hostTriosAfter: 2, guestTriosAfter: 1, secondsAfterMatchStart: 41),
    previewEvent(claimerIsLocal: false, claimerName: "Kat", trioIndices: [9, 10, 11], hostScoreAfter: 5,  guestScoreAfter: 6,  hostTriosAfter: 2, guestTriosAfter: 2, secondsAfterMatchStart: 64),
    previewEvent(claimerIsLocal: true,  claimerName: "You", trioIndices: [0, 4, 8],  hostScoreAfter: 7,  guestScoreAfter: 6,  hostTriosAfter: 3, guestTriosAfter: 2, secondsAfterMatchStart: 89),
    previewEvent(claimerIsLocal: false, claimerName: "Kat", trioIndices: [1, 5, 9],  hostScoreAfter: 7,  guestScoreAfter: 9,  hostTriosAfter: 3, guestTriosAfter: 3, secondsAfterMatchStart: 112),
    previewEvent(claimerIsLocal: true,  claimerName: "You", trioIndices: [2, 6, 10], hostScoreAfter: 10, guestScoreAfter: 9,  hostTriosAfter: 4, guestTriosAfter: 3, secondsAfterMatchStart: 135)
]

#Preview("Mid-match — both prev/next enabled") {
    NavigationStack {
        VersusClaimDetailView(
            history: previewHistory,
            variant: .firstTo10,
            isHost: true,
            remoteDisplayName: "Kat",
            startIndex: 2
        )
    }
}

#Preview("First claim — prev disabled") {
    NavigationStack {
        VersusClaimDetailView(
            history: previewHistory,
            variant: .firstTo10,
            isHost: true,
            remoteDisplayName: "Kat",
            startIndex: 0
        )
    }
}

#Preview("Last claim — next disabled") {
    NavigationStack {
        VersusClaimDetailView(
            history: previewHistory,
            variant: .firstTo10,
            isHost: true,
            remoteDisplayName: "Kat",
            startIndex: previewHistory.count - 1
        )
    }
}
