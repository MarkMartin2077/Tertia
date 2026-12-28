import Foundation
import Testing
@testable import Tertia

@MainActor
@Suite("Mastery and targeted practice")
struct MasteryTests {
    @Test("Weekly goals reset while lifetime progress and badges survive")
    func rollover() throws {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        var progress = Mastery()
        progress.startWeekIfNeeded(date)
        progress.trios = 1000
        progress.weeklyTrios = 50
        progress.weeklyClean = 4
        let data = try JSONEncoder().encode(progress)
        var saved = Mastery.load(data)
        saved.startWeekIfNeeded(date)
        #expect(saved.weeklyTrios == 50)
        saved.startWeekIfNeeded(date.addingTimeInterval(8 * 86_400))
        #expect(saved.weeklyTrios == 0)
        #expect(saved.weeklyClean == 0)
        #expect(saved.trios == 1000)
        #expect(saved.badges.filter(\.earned).count == 2)
    }

    @Test("Only newly unlocked rewards appear in the summary")
    func unlocks() {
        var progress = Mastery()
        progress.trios = 1
        #expect(progress.rewards(since: Mastery()) == ["First Sight", "Lagoon board"])
        let previous = progress
        progress.trios = 50
        #expect(progress.rewards(since: previous) == ["Orchard board"])
        #expect(progress.rewards(since: progress).isEmpty)
    }

    @Test("Versus trios count toward the week and lifetime, and past matches are added once")
    func versusTrios() throws {
        let suite = "test-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        func saved() -> Mastery { Mastery.load(defaults.data(forKey: Mastery.key) ?? Data()) }
        func match(_ trios: Int, at date: Date) -> VersusMatchRecord {
            VersusMatchRecord(date: date, opponentDisplayName: nil, yourScore: 0, opponentScore: 0,
                              yourTrios: trios, opponentTrios: 9, outcome: .loss)
        }
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let past = [match(7, at: now.addingTimeInterval(-30 * 86_400)), match(5, at: now)]

        Mastery.countPastVersus(past, defaults: defaults, now: now)
        #expect(saved().trios == 12)
        #expect(saved().weeklyTrios == 5)

        Mastery.recordVersus(trios: 4, defaults: defaults, now: now)
        Mastery.countPastVersus(past + [match(4, at: now)], defaults: defaults, now: now)
        #expect(saved().trios == 16)
        #expect(saved().weeklyTrios == 9)
    }

    @Test("A locked board falls back to Paper until its goal is met")
    func lockedBoards() {
        #expect(BoardTheme.orchard.unlocked(with: 49) == .paper)
        #expect(BoardTheme.orchard.unlocked(with: 50) == .orchard)
        #expect(BoardTheme.dusk.unlocked(with: 249) == .paper)
        #expect(BoardTheme.paper.unlocked(with: 0) == .paper)
    }

    @Test("Most frequent failure is selected for practice")
    func focus() {
        var progress = Mastery()
        #expect(progress.focus == nil)
        progress.wrong = 4
        progress.failures = ["shape": 1, "fill": 3, "count": 2]
        #expect(progress.focus == .fill)
    }

    @Test("All generated drills isolate the requested attribute")
    func drills() {
        for attribute in CardAttribute.allCases {
            for valid in [true, false] {
                for _ in 0..<12 {
                    let question = DrillQuestion(attribute, valid: valid)
                    let result = explain(question.cards)
                    #expect(result.isSet == valid)
                    let expected = valid ? [] : [attribute]
                    #expect(result.failingAttributes == expected)
                }
            }
        }
    }
}
