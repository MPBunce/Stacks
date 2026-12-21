import Foundation
import Testing
@testable import Stacks

/// Big moments (level-ups, badges) are celebrated once, even if XP drops and comes back.
@MainActor
struct RewardCenterTests {
    func defaults() -> UserDefaults {
        let name = "RewardCenterTests-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }
    func game(_ amount: Double) -> SaveGame {
        SaveGame(saves: amount > 0 ? [SaveEvent(date: .now, amount: amount)] : [])
    }

    @Test func firstLevelUpIsCelebrated() {
        let center = RewardCenter(), d = defaults()
        center.award(before: game(10), after: game(60), goalDone: nil, defaults: d)   // 60 → 110 XP: level 2
        #expect(center.banner?.leveledUp == true)
    }

    @Test func regainingALevelIsNotCelebratedAgain() {
        let center = RewardCenter(), d = defaults()
        center.award(before: game(10), after: game(60), goalDone: nil, defaults: d)
        // The save is deleted (back to level 1), then made again.
        center.award(before: game(10), after: game(60), goalDone: nil, defaults: d)
        #expect(center.banner?.leveledUp == false)
        #expect(center.banner?.newBadges.isEmpty == true)
    }

    @Test func badgesAreCelebratedOnce() {
        let center = RewardCenter(), d = defaults()
        center.award(before: game(0), after: game(5), goalDone: nil, defaults: d)
        #expect(center.banner?.newBadges.map(\.id) == ["first"])
        center.award(before: game(0), after: game(5), goalDone: nil, defaults: d)
        #expect(center.banner?.newBadges.isEmpty == true)
    }
}
