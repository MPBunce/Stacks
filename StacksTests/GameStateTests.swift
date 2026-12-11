import Foundation
import SwiftData
import Testing
@testable import Stacks

/// Working the game out from the store: months on plan and the cached result.
@MainActor
struct GameStateTests {
    let context: ModelContext
    let expenses = Budget(name: "Expenses", category: .expenses, limit: 1_000)
    let savings = Budget(name: "Savings", category: .savings, limit: 200)

    init() throws {
        let container = try ModelContainer(
            for: Budget.self, Expense.self, RecurringExpense.self, Subcategory.self, SavingsGoal.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        context = ModelContext(container)
        context.insert(expenses)
        context.insert(savings)
    }

    func monthsAgo(_ n: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: 3, to:
            Calendar.current.date(byAdding: .month, value: -n, to: ViewMonth.currentStart)!)!
    }
    func add(_ amount: Double, to budget: Budget, monthsAgo n: Int) {
        context.insert(Expense(title: "x", amount: amount, date: monthsAgo(n), budget: budget))
    }

    @Test func countsFinishedMonthsWithinPlan() throws {
        add(500, to: expenses, monthsAgo: 1)    // within the 1,000 plan
        add(1_500, to: expenses, monthsAgo: 2)  // over
        add(50, to: savings, monthsAgo: 3)      // only a save: active and within plan
        add(100, to: expenses, monthsAgo: 0)    // this month isn't finished yet
        try context.save()
        #expect(GameState.monthsOnPlan(budgets: [expenses, savings], income: 0) == 2)
    }

    @Test func incomeSetsThePlan() throws {
        add(900, to: expenses, monthsAgo: 1)
        try context.save()
        // Income 1,000 minus the 200 savings target leaves 800 to spend, so 900 is over.
        #expect(GameState.monthsOnPlan(budgets: [expenses, savings], income: 1_000) == 0)
    }

    @Test func cachedGameUpdatesWhenASaveIsAdded() throws {
        let before = GameState.make(budgets: [expenses, savings], goals: [], income: 0)
        context.insert(Expense(title: "save", amount: 40, date: .now, budget: savings))
        try context.save()
        let after = GameState.make(budgets: [expenses, savings], goals: [], income: 0)
        #expect(after.total == before.total + 40)
    }
}
