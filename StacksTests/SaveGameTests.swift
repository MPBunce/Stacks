import Foundation
import Testing
@testable import Stacks

/// The savings game's rules: XP, levels, streaks and badges.
/// Fixed calendar and "now" (Thursday 10 Dec 2026, weeks start Sunday) so results don't depend on the test machine.
struct SaveGameTests {
    static let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 1
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()
    static let now = ISO8601DateFormatter().date(from: "2026-12-10T12:00:00Z")!

    func day(_ daysAgo: Int) -> Date { Self.cal.date(byAdding: .day, value: -daysAgo, to: Self.now)! }
    func game(_ saves: [(Int, Double)], months: Int = 0, goalsSet: Int = 0, goalsDone: Int = 0,
              currency: String = "USD") -> SaveGame {
        SaveGame(saves: saves.map { SaveEvent(date: day($0.0), amount: $0.1) }, monthsOnPlan: months,
                 goalsSet: goalsSet, goalsDone: goalsDone, currency: currency, now: Self.now, calendar: Self.cal)
    }

    @Test func emptyHistoryStartsAtLevelOne() {
        let g = game([])
        #expect(g.level == 1)
        #expect(g.xp == 0)
        #expect(g.streak == 0)
    }

    @Test func streakCountsThisWeekAndTheWeeksBefore() {
        let g = game([(0, 50), (7, 20), (14, 30.9), (35, 10)])
        #expect(g.streak == 3)
        #expect(g.bestStreak == 3)
        #expect(g.savedThisWeek)
        #expect(g.xp == 110 + 4 * SaveGame.xpPerWeek)   // whole dollars + one bonus per week with a save
    }

    @Test func streakStaysAliveUntilTheWeekEnds() {
        let g = game([(7, 1), (14, 1)])
        #expect(g.streak == 2)
        #expect(!g.savedThisWeek)
    }

    @Test func missedWeekBreaksTheStreak() {
        let g = game([(21, 1)])
        #expect(g.streak == 0)
        #expect(g.bestStreak == 1)
    }

    @Test func previewIncludesTheNewWeekBonusOnlyOnce() {
        #expect(game([(7, 1)]).xpFor(save: 25) == 25 + SaveGame.xpPerWeek)
        #expect(game([(0, 1)]).xpFor(save: 25) == 25)
    }

    @Test func levelThresholds() {
        #expect(SaveGame.level(for: 99) == 1)
        #expect(SaveGame.level(for: 100) == 2)
        #expect(SaveGame.level(for: 16_500) == 15)
        #expect(SaveGame.level(for: 20_500) == 16)
        #expect(SaveGame.floor(of: 16) == 20_500)
    }

    @Test func progressWithinALevel() {
        let g = game([(0, 125)])   // 125 + 50 = 175 XP, halfway through level 2 (100–250)
        #expect(g.level == 2)
        #expect(abs(g.levelProgress - 0.5) < 0.001)
        #expect(g.xpToNext == 75)
    }

    @Test func badges() {
        #expect(game([(0, 50), (7, 20), (14, 30.9)]).earnedBadges.map(\.id) == ["first", "100"])
        let ids = game([(0, 600)], months: 1, goalsSet: 1, goalsDone: 1).earnedBadges.map(\.id)
        #expect(ids.contains("big"))
        #expect(ids.contains("goal1"))
        #expect(ids.contains("plan1"))
    }

    @Test func negativeAmountsAreIgnored() {
        #expect(game([(0, -5)]).saveCount == 0)
    }

    // MARK: Currency fairness

    @Test func yenEarnsXPAtTheSamePaceAsDollars() {
        let dollars = game([(0, 100)], currency: "USD")
        let yen = game([(0, 10_000)], currency: "JPY")
        #expect(yen.xp == dollars.xp)
        #expect(yen.level == dollars.level)
        #expect(yen.xpFor(save: 5_000) == dollars.xpFor(save: 50))
    }

    @Test func wonDoesNotMaxOutOnOneSave() {
        #expect(game([(0, 1_000_000)], currency: "KRW").level < 10)
    }

    @Test func moneyBadgesScaleWithTheCurrency() {
        let yen = game([(0, 9_999)], currency: "JPY")
        #expect(!yen.earnedBadges.map(\.id).contains("100"))
        #expect(game([(0, 10_000)], currency: "JPY").earnedBadges.map(\.id).contains("100"))
        let badge = yen.badges.first { $0.id == "100" }!
        #expect(badge.detail.contains("10,000"))
    }

    @Test func unknownCurrenciesCountOneToOne() {
        #expect(SaveGame.unit(for: "XYZ") == 1)
        #expect(SaveGame.unit(for: "EUR") == 1)
    }
}
