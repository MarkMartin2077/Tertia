import Foundation

/// Small local summary. No individual guesses or card identities are retained.
struct Mastery: Codable {
    static let key = "mastery.v1"
    var tutorialCompleted: Bool?
    var trios = 0
    var peakRun = 0
    var sharpEye = false
    var perfect = false
    var cleanDaily = false
    var bestDaily = 0
    var wrong = 0
    var failures: [String: Int] = [:]
    var weekStart: Date?
    var weeklyTrios = 0
    var weeklyClean = 0
    /// Set once Versus matches saved before they counted have been added.
    var countedPastVersus: Bool?

    static func load(_ data: Data) -> Self {
        (try? JSONDecoder().decode(Self.self, from: data)) ?? Self()
    }

    @discardableResult
    private static func update(defaults: UserDefaults = .standard, _ body: (inout Self) -> Void) -> Self {
        var value = load(defaults.data(forKey: key) ?? Data())
        body(&value)
        if let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: key)
        }
        return value
    }

    static func finishTutorial(defaults: UserDefaults) {
        update(defaults: defaults) { $0.tutorialCompleted = true }
    }

    static func recordVersus(trios: Int, defaults: UserDefaults = .standard, now: Date = .now) {
        guard trios > 0 else { return }
        update(defaults: defaults) { progress in
            progress.startWeekIfNeeded(now)
            progress.trios += trios
            progress.weeklyTrios += trios
        }
    }

    /// Adds saved Versus matches once. Call at launch, before a new match can be recorded.
    static func countPastVersus(
        _ matches: [VersusMatchRecord], defaults: UserDefaults = .standard, now: Date = .now
    ) {
        guard load(defaults.data(forKey: key) ?? Data()).countedPastVersus != true else { return }
        update(defaults: defaults) { progress in
            progress.startWeekIfNeeded(now)
            progress.countedPastVersus = true
            for match in matches {
                progress.trios += match.yourTrios
                if Calendar.current.isDate(match.date, equalTo: now, toGranularity: .weekOfYear) {
                    progress.weeklyTrios += match.yourTrios
                }
            }
        }
    }

    static func missed(_ attributes: [CardAttribute]) {
        guard !attributes.isEmpty else { return }
        update { progress in
            progress.wrong += 1
            for attribute in attributes {
                progress.failures[attribute.rawValue, default: 0] += 1
            }
        }
    }

    @MainActor
    static func record(game: SetGame, hints: Int, mistakes: Int, dailyStreak: Int) -> [String] {
        guard game.totalSetsFound > 0 else { return [] }
        var before = Mastery()
        let after = update { progress in
            before = progress
            progress.startWeekIfNeeded(.now)
            progress.trios += game.totalSetsFound
            progress.weeklyTrios += game.totalSetsFound
            progress.peakRun = max(progress.peakRun, game.longestStreak)
            progress.bestDaily = max(progress.bestDaily, dailyStreak)
            if let fastest = game.fastestSetSeconds, fastest < 2, hints == 0 {
                progress.sharpEye = true
            }
            if game.mode == .normal && mistakes == 0 { progress.perfect = true }
            if hints == 0 && game.mode != .practice {
                progress.weeklyClean += 1
                if game.mode == .daily { progress.cleanDaily = true }
            }
        }
        return after.rewards(since: before)
    }

    mutating func startWeekIfNeeded(_ date: Date) {
        let start = Calendar.current.dateInterval(of: .weekOfYear, for: date)?.start
        if weekStart != start {
            weekStart = start
            weeklyTrios = 0
            weeklyClean = 0
        }
    }

    func rewards(since before: Mastery) -> [String] {
        let owned = Set(before.badges.filter(\.earned).map(\.id))
        let newBadges = badges.filter { $0.earned && !owned.contains($0.id) }.map(\.id)
        let boards = BoardTheme.allCases.filter { $0.goal > before.trios && $0.goal <= trios }
        return newBadges + boards.map { $0.rawValue.capitalized + " board" }
    }

    var focus: CardAttribute? {
        guard wrong > 0 else { return nil }
        return CardAttribute.allCases.max {
            failures[$0.rawValue, default: 0] < failures[$1.rawValue, default: 0]
        }
    }

    struct Badge: Identifiable {
        let id: String
        let goal: String
        let earned: Bool
        init(_ name: String, _ goal: String, _ earned: Bool) {
            self.id = name
            self.goal = goal
            self.earned = earned
        }
    }

    var badges: [Badge] {
        [
            Badge("Trio Scholar", "Complete the tutorial", tutorialCompleted == true),
            Badge("First Sight", "Finish a round with a trio", trios > 0),
            Badge("Perfect Run", "Finish Classic without a mistake", perfect),
            Badge("Sharp Eye", "Find a trio in under 2 seconds in a hint-free round", sharpEye),
            Badge("Unassisted", "Finish today’s Daily without hints", cleanDaily),
            Badge("On Fire", "Chain 5 trios in a row", peakRun >= 5),
            Badge("Consistent", "Reach a 7-day Daily streak", bestDaily >= 7),
            Badge("Pattern Master", "Find 1,000 trios", trios >= 1000)
        ]
    }
}
