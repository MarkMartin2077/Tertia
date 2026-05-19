//
//  VersusClaimEvent.swift
//  Tertia
//
//  Created by Mark Martin on 5/18/26.
//

import Foundation

/// A single successful claim during a versus match. Captures enough state
/// that the post-match history view can render the board exactly as it was
/// at the moment of the claim, with the claimed trio highlighted.
///
/// Captured at the top of `VersusGame.applyValidMatch` so the snapshot is
/// pre-mutation (the trio is still on the board when we copy `boardSlots`).
/// Both host and guest end up appending — host directly after self-arbitrating,
/// guest after applying the host's authoritative result.
nonisolated struct VersusClaimEvent: Identifiable, Hashable, Codable {
    /// Equal to the originating `claimID` so duplicate-claim handling
    /// stays consistent with the rest of the arbitration pipeline.
    let id: UUID
    let claimer: VersusPlayerID
    /// Human-readable name of the claimer at the moment of the claim.
    /// Resolved per-peer at append time — each peer's history will show
    /// names from its own `localDisplayName` / `remoteDisplayName`
    /// perspective.
    let claimerDisplayName: String
    /// Whether the claimer is the local player from this peer's perspective.
    /// Drives "You" framing in the history header.
    let claimerIsLocal: Bool
    /// The full board the trio was sitting in, pre-removal. Stored as
    /// concrete `SetCard` values so the history view can render via
    /// `SetCardView` without any extra resolution step.
    let boardSnapshot: [SetCard]
    /// The 3 cards claimed. Their `.id`s are a strict subset of
    /// `boardSnapshot.map(\.id)`.
    let trio: [SetCard]
    let claimedAt: Date
    /// Score for both sides **after** this claim was applied. Lets the
    /// history view show a running scoreboard alongside each stage.
    let hostScoreAfter: Int
    let guestScoreAfter: Int
    let hostTriosAfter: Int
    let guestTriosAfter: Int
}
