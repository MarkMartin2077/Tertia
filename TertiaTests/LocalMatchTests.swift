import Testing
import Foundation
@testable import Tertia

@Suite("Offline play")
struct LocalMatchTests {
    @Test func challengeRoundTrip() {
        let challenge = FriendChallenge(seed: 282345, target: 86)
        #expect(FriendChallenge(message: "Try this\n" + challenge.code.lowercased()) == challenge)
        for bad in ["T1-0-1", "T1-1--2", "T1-1-400", "T1-!-22", "T2-1-2"] {
            #expect(FriendChallenge(message: bad) == nil)
        }
    }

    @Test func handoffAndWin() throws {
        let match = LocalMatch(pace: nil)
        for i in 0..<9 {
            #expect(match.phase == .handoff)
            #expect(match.active == i % 2)
            let trio = try #require(match.board.findSetOnBoard())
            match.tap(trio[0])
            #expect(match.selection.isEmpty)
            match.start()
            for card in trio { match.tap(card) }
            #expect(match.phase == .reveal)
            match.advance()
            #expect(match.selection.isEmpty)
        }
        #expect(match.points == [5, 4])
        #expect(match.phase == .finished)
    }

    @Test func lateTapCannotBeatComputer() throws {
        let match = LocalMatch(pace: .quick)
        let trio = try #require(match.board.findSetOnBoard())
        match.tap(trio[0])
        match.tap(trio[1])
        match.tap(trio[2], now: match.deadline)
        match.expire(now: match.deadline)
        #expect(match.points == [0, 1])
        #expect(match.board.isSet(Array(match.selection)))
        match.advance()
        #expect(match.phase == .searching)
    }

    @Test func missKeepsOriginalComputerDeadline() throws {
        let match = LocalMatch(pace: .steady)
        let deadline = match.deadline
        let trio = try #require(match.board.findSetOnBoard())
        let other = try #require(match.board.boardSlots.first { !trio.contains($0) })
        match.tap(trio[0])
        match.tap(trio[1])
        match.tap(other)
        #expect(match.invalid)
        match.advance()
        #expect(match.deadline == deadline)
        #expect(match.points == [0, 0])
    }
}
