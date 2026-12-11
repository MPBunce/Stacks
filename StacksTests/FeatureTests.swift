import Foundation
import SwiftData
import Testing
@testable import Stacks

/// Debts, stickers and skipped buys.
@MainActor
struct FeatureTests {
    func debt(_ name: String, owed: Double, apr: Double, paid: Double = 0, in context: ModelContext) -> SavingsGoal {
        let d = SavingsGoal(name: name, target: owed)
        (d.isDebt, d.apr) = (true, apr)
        context.insert(d)
        if paid > 0 { context.insert(Expense(title: name, amount: paid, budget: nil, goal: d)) }
        return d
    }

    @Test func payoffOrders() throws {
        let container = try ModelContainer(for: Budget.self, Expense.self, RecurringExpense.self, Subcategory.self, SavingsGoal.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let ctx = ModelContext(container)
        let card = debt("Card", owed: 2000, apr: 24, in: ctx)
        let car = debt("Car", owed: 900, apr: 5, in: ctx)
        let done = debt("Phone", owed: 100, apr: 0, paid: 100, in: ctx)
        try ctx.save()
        #expect(PayoffOrder.snowball.sorted([card, car, done]).map(\.name) == ["Car", "Card"])
        #expect(PayoffOrder.avalanche.sorted([card, car, done]).map(\.name) == ["Card", "Car"])
        #expect(abs(card.monthlyInterest - 40) < 0.01)
    }

    @Test func stickersUnlockWithProgress() {
        let none = SaveGame(saves: [])
        #expect(none.unlockedCollectibles.isEmpty)
        let some = SaveGame(saves: [SaveEvent(date: .now, amount: 1000)], monthsOnPlan: 2, goalsSet: 1, goalsDone: 1)
        #expect(some.unlockedCollectibles.count == some.collectionPoints)
        #expect(some.unlockedCollectibles.first?.id == "toast")
    }

    @Test func skippedBuysCountForWillpower() {
        let saves = (0..<3).map { _ in SaveEvent(date: .now, amount: 10, skipped: true) }
        let g = SaveGame(saves: saves)
        #expect(g.skips == 3)
        #expect(g.earnedBadges.map(\.id).contains("skip3"))
    }

    @Test func newStickersAreCelebratedOnce() {
        let name = "FeatureTests-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        let center = RewardCenter()
        let before = SaveGame(saves: [], monthsOnPlan: 0)
        let after = SaveGame(saves: [SaveEvent(date: .now, amount: 5)], monthsOnPlan: 1)
        center.award(before: before, after: after, goalDone: nil, defaults: d)
        #expect(center.banner?.newCollectibles.isEmpty == false)
        center.award(before: before, after: after, goalDone: nil, defaults: d)
        #expect(center.banner?.newCollectibles.isEmpty == true)
    }
}
