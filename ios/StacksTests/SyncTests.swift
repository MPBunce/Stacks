import Foundation
import SwiftData
import Testing
@testable import Stacks

/// Plan history, and cleaning up after two devices sync.
@MainActor
@Suite(.serialized)
struct SyncTests {
    /// Held for the whole test: a context doesn't keep its container alive.
    let container: ModelContainer

    init() throws {
        container = try ModelContainer(for: Budget.self, Expense.self, RecurringExpense.self, Subcategory.self, SavingsGoal.self,
                                       configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }

    func context() throws -> ModelContext { container.mainContext }

    func monthsAgo(_ n: Int) -> Date {
        Calendar.current.date(byAdding: .month, value: -n, to: .now)!
    }

    @Test func historyKeepsPastValues() {
        var h = PlanHistory("")
        #expect(h.value(in: .now, current: 400) == 400)
        h.change(from: 400, to: 300, now: .now)
        #expect(h.value(in: monthsAgo(3), current: 300) == 400)
        #expect(h.value(in: .now, current: 300) == 300)
        h.change(from: 300, to: 350, now: .now)   // second change in the same month replaces it
        #expect(h.entries.count == 2)
        #expect(PlanHistory(h.text) == h)
    }

    @Test func cuttingABudgetKeepsPastMonthsOnPlan() throws {
        UserDefaults.standard.removeObject(forKey: IncomeStore.logKey)
        let ctx = try context()
        let food = Budget(name: "Food", category: .expenses, limit: 1000)
        ctx.insert(food)
        ctx.insert(Expense(title: "Groceries", amount: 900, date: monthsAgo(2), budget: food))
        try ctx.save()
        #expect(GameState.monthsOnPlan(budgets: [food], income: 0) == 1)

        food.setLimit(500)
        #expect(food.limit(in: monthsAgo(2)) == 1000)
        #expect(food.limit(in: .now) == 500)
        #expect(GameState.monthsOnPlan(budgets: [food], income: 0) == 1)
        #expect(MonthSummary(budgets: [food], income: 0, month: monthsAgo(2)).isOver == false)
    }

    @Test func incomeChangesKeepPastMonths() {
        let defaults = UserDefaults.standard
        let saved = (defaults.object(forKey: IncomeStore.key), defaults.object(forKey: IncomeStore.logKey))
        defer {
            defaults.set(saved.0, forKey: IncomeStore.key)
            defaults.set(saved.1, forKey: IncomeStore.logKey)
        }
        defaults.set(3000.0, forKey: IncomeStore.key)
        defaults.removeObject(forKey: IncomeStore.logKey)
        IncomeStore.set(2000)
        #expect(IncomeStore.income(in: monthsAgo(1), current: 2000) == 3000)
        #expect(IncomeStore.income(in: .now, current: 2000) == 2000)
    }

    @Test func duplicateOccurrencesFromTwoDevicesAreRemoved() throws {
        let ctx = try context()
        let bills = Budget(name: "Bills", category: .expenses, limit: 2000)
        ctx.insert(bills)
        let rent = RecurringExpense(title: "Rent", amount: 1200, frequency: .monthly, startDate: monthsAgo(2), budget: bills)
        ctx.insert(rent)
        RecurringEngine.process(in: ctx)
        let made = bills.expenseList.count
        #expect(made == 3)

        // The other device hadn't seen those yet and made the same ones.
        rent.generatedCount = 0
        RecurringEngine.process(in: ctx)
        #expect(bills.expenseList.count == made * 2)

        SyncCleanup.run(in: ctx)
        let left = try ctx.fetch(FetchDescriptor<Expense>())
        #expect(left.count == made)
        #expect(Set(left.map(\.recurringKey)).count == made)
    }

    @Test func handEnteredLookalikesAreKept() throws {
        let ctx = try context()
        let bills = Budget(name: "Bills", category: .expenses, limit: 2000)
        ctx.insert(bills)
        ctx.insert(Expense(title: "Coffee", amount: 4, budget: bills))
        ctx.insert(Expense(title: "Coffee", amount: 4, budget: bills))
        try ctx.save()
        SyncCleanup.run(in: ctx)
        #expect(try ctx.fetch(FetchDescriptor<Expense>()).count == 2)
    }

    @Test func twoSavingsBudgetsMergeIntoOne() throws {
        let ctx = try context()
        let first = Budget(name: "Savings", category: .savings, limit: 0)
        first.createdAt = monthsAgo(1)
        let second = Budget(name: "Savings", category: .savings, limit: 300)
        let mine = Budget(name: "House fund", category: .savings, limit: 500)
        [first, second, mine].forEach(ctx.insert)
        ctx.insert(Expense(title: "Save", amount: 50, budget: first))
        ctx.insert(Expense(title: "Save", amount: 70, budget: second))
        try ctx.save()

        SyncCleanup.run(in: ctx)
        let budgets = try ctx.fetch(FetchDescriptor<Budget>())
        #expect(budgets.count == 2)
        let kept = try #require(budgets.first { $0.name == "Savings" })
        #expect(kept.expenseList.map(\.amount).sorted() == [50, 70])
        #expect(kept.limit == 300)
        #expect(try ctx.fetch(FetchDescriptor<Expense>()).count == 2)
    }

    @Test func rewardRecordsMergeInsteadOfOverwriting() {
        let s = CloudSettings.shared
        #expect(s.merge(RewardCenter.bestLevelKey, incoming: 4, existing: 7) as? Int == 7)
        #expect(s.merge(RewardCenter.celebratedKey, incoming: ["a", "b"], existing: ["b", "c"]) as? [String] == ["a", "b", "c"])
        #expect(s.merge(IncomeStore.key, incoming: 2500.0, existing: 3000.0) as? Double == 2500)
    }
}

extension SyncTests {
    @Test func deletingASavingsBudgetKeepsItsSaves() throws {
        let ctx = try context()
        let main = Budget(name: "Savings", category: .savings, limit: 100)
        let trip = Budget(name: "Trip", category: .savings, limit: 200)
        [main, trip].forEach(ctx.insert)
        ctx.insert(Expense(title: "Save", amount: 40, budget: trip))
        try ctx.save()
        trip.delete(movingEverythingTo: main, in: ctx)
        #expect(try ctx.fetch(FetchDescriptor<Budget>()).count == 1)
        #expect(main.expenseList.map(\.amount) == [40])
    }
}

