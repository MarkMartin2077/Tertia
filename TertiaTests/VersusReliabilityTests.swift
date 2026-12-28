import Foundation
import Testing
@testable import Tertia

/// Two paired games on an in-memory transport, each with its own clock.
@Suite("Versus reliability", .serialized)
@MainActor
struct VersusReliabilityTests {
    private final class Clock {
        var now = Date(timeIntervalSince1970: 1_000_000)
    }

    private struct Match {
        let host: VersusGame
        let guest: VersusGame
        let hostClock: Clock
        let guestClock: Clock
        let hostTransport: StubMatchTransport
        let guestTransport: StubMatchTransport
    }

    private func makeMatch(
        variant: VersusVariant = .normal,
        hostConfirmation: TimeInterval = 15,
        hostRematch: TimeInterval = 15
    ) -> Match {
        let hostTransport = StubMatchTransport(localPlayerID: "P-1", remotePlayerID: "P-2")
        let guestTransport = StubMatchTransport(localPlayerID: "P-2", remotePlayerID: "P-1")
        hostTransport.peer = guestTransport
        guestTransport.peer = hostTransport
        let timings = MatchSessionTimings(heartbeatInterval: .seconds(5), disconnectGrace: .seconds(60),
                                          watchdogPoll: .seconds(1))
        let hostSession = MatchSession(transport: hostTransport, timings: timings)
        let guestSession = MatchSession(transport: guestTransport, timings: timings)
        hostSession.start()
        guestSession.start()
        let hostClock = Clock()
        let guestClock = Clock()
        return Match(
            host: VersusGame(session: hostSession, variant: variant, rematchTimeoutDuration: hostRematch,
                             confirmationTimeoutDuration: hostConfirmation, clock: { hostClock.now }),
            guest: VersusGame(session: guestSession, variant: variant, clock: { guestClock.now }),
            hostClock: hostClock, guestClock: guestClock,
            hostTransport: hostTransport, guestTransport: guestTransport
        )
    }

    /// Waits for a condition instead of a fixed delay, so a pass is quick.
    private func eventually(_ condition: () -> Bool) async -> Bool {
        for _ in 0..<150 {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(20))
        }
        return condition()
    }

    private func play(_ match: Match) async {
        await match.host.start()
        await match.guest.start()
        await match.host.acceptMatch()
        await match.guest.acceptMatch()
        #expect(await eventually { match.host.hasReceivedDeck && match.guest.hasReceivedDeck })
        // Nine cards of one count and fill always hold several trios.
        let board = CardShape.allCases.flatMap { shape in
            CardColor.allCases.map { SetCard(shape: shape, count: .one, color: $0, fill: .filled) }
        }
        match.host.setGame.boardSlots = board
        match.guest.setGame.boardSlots = board
    }

    private func tap(_ indices: [Int], in game: VersusGame, of board: [SetCard]) async {
        for index in indices { await game.toggleSelection(board[index]) }
    }

    @Test("Cards the opponent takes leave your selection")
    func takenCardsAreDeselected() async {
        let match = makeMatch()
        await play(match)
        let board = match.host.setGame.boardSlots
        await tap([0, 4], in: match.host, of: board)
        await tap([0, 1, 2], in: match.guest, of: board)
        #expect(await eventually { match.host.guestTrios == 1 })
        #expect(match.host.selectedCards == [board[4]])
    }

    @Test("A miss ends the combo even when the next trio is quick")
    func missEndsCombo() async {
        let match = makeMatch()
        await play(match)
        let board = match.host.setGame.boardSlots
        await tap([0, 1, 2], in: match.host, of: board)
        await tap([3, 4, 6], in: match.host, of: board)
        match.hostClock.now += 2
        await tap([3, 4, 5], in: match.host, of: board)
        #expect(match.host.hostTrios == 2)
        #expect(match.host.hostMultiplier == 1)
    }

    @Test("Co-op combos survive different device clocks")
    func coopClockSkew() async {
        let match = makeMatch(variant: .coop)
        await play(match)
        match.guestClock.now += 60
        let board = match.host.setGame.boardSlots
        await tap([0, 1, 2], in: match.host, of: board)
        #expect(await eventually { match.guest.hostTrios == 1 })
        await tap([3, 4, 5], in: match.guest, of: board)
        #expect(await eventually { match.guest.guestTrios == 1 })
        #expect(match.host.teamMultiplier == 2)
        #expect(match.guest.teamMultiplier == 2)
        #expect(match.host.teamScore == match.guest.teamScore)
    }

    @Test("A rematch starts with an empty claim history")
    func rematchClearsHistory() async {
        let match = makeMatch()
        await play(match)
        await tap([0, 1, 2], in: match.host, of: match.host.setGame.boardSlots)
        #expect(await eventually { match.guest.claimHistory.count == 1 })
        await match.guest.forfeit()
        #expect(await eventually { match.host.outcome == .win })
        await match.host.requestRematch()
        #expect(await eventually { match.guest.rematchState == .opponentRequested })
        await match.guest.requestRematch()
        #expect(await eventually { match.host.outcome == nil && match.guest.hasReceivedDeck })
        #expect(match.host.claimHistory.isEmpty)
        #expect(match.guest.claimHistory.isEmpty)
    }

    @Test("An opponent who leaves before the match starts gives no win")
    func leavingBeforeStart() async {
        let match = makeMatch()
        await match.host.start()
        await match.host.acceptMatch()
        match.hostTransport.emitEvent(.disconnected("P-2"))
        #expect(await eventually { match.host.phase == .ended })
        #expect(match.host.outcome == nil)
    }

    @Test("A confirmation timeout releases both players without a result")
    func confirmationTimeout() async {
        let match = makeMatch(hostConfirmation: 0.1)
        await match.host.start()
        await match.guest.start()
        #expect(await eventually { match.guest.phase == .ended })
        #expect(match.host.outcome == nil)
        #expect(match.guest.outcome == nil)
    }

    @Test("An expired rematch request can't be accepted")
    func expiredRematch() async {
        let match = makeMatch(hostRematch: 0.3)
        await play(match)
        await match.guest.forfeit()
        #expect(await eventually { match.host.outcome == .win })
        await match.host.requestRematch()
        #expect(await eventually { match.guest.rematchState == .opponentRequested })
        #expect(await eventually { match.guest.rematchState == .opponentDeclined })
        await match.guest.requestRematch()
        #expect(match.guest.outcome == .forfeit)
    }

    @Test("A long absence counts as a forfeit, a short one doesn't")
    func longAbsence() async {
        let match = makeMatch()
        await play(match)
        match.host.suspend()
        match.hostClock.now += 14
        await match.host.resume()
        #expect(match.host.outcome == nil)
        match.host.suspend()
        match.hostClock.now += 15
        await match.host.resume()
        #expect(match.host.outcome == .forfeit)
        #expect(await eventually { match.guest.outcome == .win })
    }

    @Test("Losing the connection while in the background isn't a win")
    func disconnectWhileAway() async {
        let match = makeMatch()
        await play(match)
        match.host.suspend()
        match.hostTransport.emitEvent(.disconnected("P-2"))
        #expect(await eventually { match.host.outcome != nil })
        #expect(match.host.outcome == .forfeit)
    }

    @Test("Backing out after accepting ends the match for both players")
    func lateDecline() async {
        let match = makeMatch()
        await match.host.start()
        await match.guest.start()
        await match.host.acceptMatch()
        await match.guest.acceptMatch()
        // The guest is already playing; the host's withdrawal arrives late.
        await match.host.declineMatch()
        await match.hostTransport.sendMessage(.matchConfirmation(by: "P-1", accepted: false, variant: .normal))
        #expect(await eventually { match.guest.phase == .ended })
        #expect(match.guest.outcome == nil)
    }

    @Test("Accepting restarts the confirmation countdown")
    func acceptRestartsCountdown() async {
        let match = makeMatch(hostConfirmation: 1)
        await match.host.start()
        await match.guest.start()
        try? await Task.sleep(for: .milliseconds(600))
        await match.host.acceptMatch()
        try? await Task.sleep(for: .milliseconds(600))
        #expect(match.host.phase == .awaitingConfirmation)
        await match.guest.acceptMatch()
        #expect(await eventually { match.host.phase == .playing })
    }
}

private extension StubMatchTransport {
    func sendMessage(_ message: VersusMessage) async {
        try? await send(JSONEncoder().encode(message), reliability: .reliable)
    }
}
