import SwiftUI

/// A short race on one device. Pass-and-play hides the board between turns.
@Observable
final class LocalMatch {
    enum Pace: String, CaseIterable {
        case relaxed = "Relaxed", steady = "Steady", quick = "Quick"

        var seconds: Int {
            switch self {
            case .relaxed: 30
            case .steady: 15
            case .quick: 7
            }
        }
    }

    enum Phase: Equatable {
        case handoff, searching, reveal, finished
    }

    let board: SetGame
    let pace: Pace?
    let goal = 5
    private(set) var phase: Phase = .handoff
    private(set) var active = 0
    private(set) var points = [0, 0]
    private(set) var selection = Set<SetCard>()
    private(set) var message = ""
    private(set) var deadline = Date.distantPast
    private(set) var invalid = false
    private var claimed = false
    /// Time left on the clock while paused, or nil while it's running.
    private var remaining: TimeInterval?
    var isPaused: Bool { remaining != nil }

    var seconds: Int { pace?.seconds ?? 20 }
    var names: [String] { pace == nil ? ["Player 1", "Player 2"] : ["You", "Computer"] }
    var outcome: String {
        guard points[0] != points[1] else { return "Draw" }
        if points[0] > points[1] { return pace == nil ? "Player 1 wins" : "You win" }
        return "\(names[1]) wins"
    }

    init(pace: Pace?, board: SetGame = SetGame(mode: .versus), now: Date = .now) {
        self.pace = pace
        self.board = board
        fillBoard()
        if pace != nil { start(now: now) }
    }

    private func fillBoard() {
        while board.canDealThree { _ = board.appendCardsFromDeck(count: 3) }
        if board.isGameOver || points.contains(goal) { phase = .finished }
    }

    func start(now: Date = .now) {
        guard phase == .handoff else { return }
        deadline = now.addingTimeInterval(Double(seconds))
        phase = .searching
        message = ""
    }

    func pause(now: Date = .now) {
        guard phase == .searching, !isPaused else { return }
        remaining = max(0, deadline.timeIntervalSince(now))
    }

    func resume(now: Date = .now) {
        guard let remaining else { return }
        deadline = now.addingTimeInterval(remaining)
        self.remaining = nil
    }

    func tap(_ card: SetCard, now: Date = .now) {
        guard phase == .searching, !isPaused, board.boardSlots.contains(card) else { return }
        guard now < deadline else { expire(now: now); return }
        if selection.remove(card) != nil { return }
        selection.insert(card)
        guard selection.count == 3 else { return }
        if board.isSet(Array(selection)) {
            claim(active)
        } else {
            invalid = true
            message = "Not a trio"
            phase = .reveal
        }
    }

    func expire(now: Date = .now) {
        guard phase == .searching, !isPaused, now >= deadline else { return }
        if pace != nil, let trio = board.findSetOnBoard() {
            selection = Set(trio)
            claim(1)
        } else {
            selection.removeAll()
            message = "Time’s up"
            phase = .reveal
        }
    }

    private func claim(_ player: Int) {
        points[player] += 1
        message = "\(names[player]) +1"
        claimed = true
        phase = .reveal
    }

    func advance(now: Date = .now) {
        guard phase == .reveal else { return }
        if claimed { board.applyAuthoritativeMatch(cards: Array(selection)) }
        let retry = invalid && pace != nil
        selection.removeAll()
        invalid = false
        claimed = false
        phase = .handoff
        fillBoard()
        guard phase != .finished else { return }
        if pace == nil {
            active = 1 - active
        } else if retry {
            phase = .searching
            message = ""
        } else {
            start(now: now)
        }
    }
}
