//
//  VersusClaimHistoryTests.swift
//  TertiaTests
//
//  Created by Mark Martin on 5/18/26.
//

import Foundation
import Testing
@testable import Tertia

@MainActor
@Suite("VersusClaimHistory", .serialized)
struct VersusClaimHistoryTests {

    // MARK: - Helpers (mirrored from VersusGameTests — those are file-private)

    private static let timings = MatchSessionTimings(
        heartbeatInterval: .milliseconds(50),
        disconnectGrace: .seconds(30),
        watchdogPoll: .milliseconds(50)
    )

    private struct Pair {
        let hostGame: VersusGame
        let guestGame: VersusGame
        let hostTransport: StubMatchTransport
        let guestTransport: StubMatchTransport
    }

    private func makePair() -> Pair {
        let hostTransport = StubMatchTransport(localPlayerID: "P-1", remotePlayerID: "P-2")
        let guestTransport = StubMatchTransport(localPlayerID: "P-2", remotePlayerID: "P-1")
        hostTransport.peer = guestTransport
        guestTransport.peer = hostTransport
        let hostSession = MatchSession(transport: hostTransport, timings: Self.timings)
        let guestSession = MatchSession(transport: guestTransport, timings: Self.timings)
        hostSession.start()
        guestSession.start()
        let hostGame = VersusGame(session: hostSession, lockoutDuration: 2.0)
        let guestGame = VersusGame(session: guestSession, lockoutDuration: 2.0)
        return Pair(
            hostGame: hostGame,
            guestGame: guestGame,
            hostTransport: hostTransport,
            guestTransport: guestTransport
        )
    }

    private func tick(_ ms: UInt64 = 500) async throws {
        try await Task.sleep(for: .milliseconds(Int(ms)))
    }

    private func startAndAcceptMatch(_ pair: Pair) async throws {
        await pair.hostGame.start()
        await pair.guestGame.start()
        try await tick()
        await pair.hostGame.acceptMatch()
        await pair.guestGame.acceptMatch()
        try await tick()
    }

    // MARK: - Tests

    @Test("Fresh game has an empty claim history")
    func emptyHistoryOnFreshGame() async throws {
        let pair = makePair()
        try await startAndAcceptMatch(pair)
        #expect(pair.hostGame.claimHistory.isEmpty)
        #expect(pair.guestGame.claimHistory.isEmpty)
    }

    @Test("Host claim appends one event to both peers' history")
    func hostClaimAppendsToBoth() async throws {
        let pair = makePair()
        try await startAndAcceptMatch(pair)

        let trio = [
            SetCard(shape: .circle, count: .one, color: .red, fill: .filled),
            SetCard(shape: .square, count: .two, color: .green, fill: .empty),
            SetCard(shape: .triangle, count: .three, color: .blue, fill: .rightHalf)
        ]
        for (i, card) in trio.enumerated() {
            pair.hostGame.setGame.boardSlots[i] = card
            pair.guestGame.setGame.boardSlots[i] = card
        }

        for card in trio {
            await pair.hostGame.toggleSelection(card)
        }
        try await tick()

        #expect(pair.hostGame.claimHistory.count == 1)
        #expect(pair.guestGame.claimHistory.count == 1)

        let hostEvent = pair.hostGame.claimHistory[0]
        // Snapshot is pre-mutation: the 3 claimed cards are still in it.
        let snapshotIDs = Set(hostEvent.boardSnapshot.map(\.id))
        let trioIDs = Set(hostEvent.trio.map(\.id))
        #expect(trioIDs.isSubset(of: snapshotIDs))
        #expect(hostEvent.trio.count == 3)

        // Post-mutation score numbers — host should have scored.
        #expect(hostEvent.hostScoreAfter > 0)
        #expect(hostEvent.guestScoreAfter == 0)
    }

    @Test("Per-peer claimer perspective: claimerIsLocal differs by peer")
    func claimerPerspectiveDiffers() async throws {
        let pair = makePair()
        try await startAndAcceptMatch(pair)

        let trio = [
            SetCard(shape: .circle, count: .one, color: .red, fill: .filled),
            SetCard(shape: .square, count: .two, color: .green, fill: .empty),
            SetCard(shape: .triangle, count: .three, color: .blue, fill: .rightHalf)
        ]
        for (i, card) in trio.enumerated() {
            pair.hostGame.setGame.boardSlots[i] = card
            pair.guestGame.setGame.boardSlots[i] = card
        }

        for card in trio { await pair.hostGame.toggleSelection(card) }
        try await tick()

        // Host claimed: from host's perspective claimerIsLocal == true;
        // from guest's perspective claimerIsLocal == false.
        #expect(pair.hostGame.claimHistory[0].claimerIsLocal == true)
        #expect(pair.guestGame.claimHistory[0].claimerIsLocal == false)
    }

    @Test("Invalid claim does NOT append to history")
    func invalidClaimSkipsHistory() async throws {
        let pair = makePair()
        try await startAndAcceptMatch(pair)

        // Plant three cards that don't form a trio (mixed fill).
        let badTrio = [
            SetCard(shape: .circle, count: .one, color: .red, fill: .filled),
            SetCard(shape: .circle, count: .one, color: .red, fill: .filled),
            SetCard(shape: .circle, count: .one, color: .red, fill: .empty)
        ]
        for (i, card) in badTrio.enumerated() {
            pair.hostGame.setGame.boardSlots[i] = card
            pair.guestGame.setGame.boardSlots[i] = card
        }

        for card in badTrio { await pair.hostGame.toggleSelection(card) }
        try await tick()

        #expect(pair.hostGame.claimHistory.isEmpty)
        #expect(pair.guestGame.claimHistory.isEmpty)
    }

    @Test("Multiple claims accumulate in order on both peers")
    func multipleClaimsAccumulate() async throws {
        let pair = makePair()
        try await startAndAcceptMatch(pair)

        let trio1 = [
            SetCard(shape: .circle, count: .one, color: .red, fill: .filled),
            SetCard(shape: .square, count: .two, color: .green, fill: .empty),
            SetCard(shape: .triangle, count: .three, color: .blue, fill: .rightHalf)
        ]
        for (i, card) in trio1.enumerated() {
            pair.hostGame.setGame.boardSlots[i] = card
            pair.guestGame.setGame.boardSlots[i] = card
        }
        for card in trio1 { await pair.hostGame.toggleSelection(card) }
        try await tick()

        let trio2 = [
            SetCard(shape: .circle, count: .two, color: .green, fill: .filled),
            SetCard(shape: .square, count: .three, color: .blue, fill: .empty),
            SetCard(shape: .triangle, count: .one, color: .red, fill: .rightHalf)
        ]
        for (i, card) in trio2.enumerated() {
            pair.hostGame.setGame.boardSlots[i] = card
            pair.guestGame.setGame.boardSlots[i] = card
        }
        for card in trio2 { await pair.hostGame.toggleSelection(card) }
        try await tick()

        #expect(pair.hostGame.claimHistory.count == 2)
        #expect(pair.guestGame.claimHistory.count == 2)
        // Order preserved.
        #expect(pair.hostGame.claimHistory[0].claimedAt <= pair.hostGame.claimHistory[1].claimedAt)
    }
}
