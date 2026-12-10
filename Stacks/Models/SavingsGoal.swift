import SwiftData
import SwiftUI

/// Something to save toward, like a trip or an emergency fund. Saves count toward it when they're tagged with it.
@Model
final class SavingsGoal {
    var name: String
    var target: Double
    var symbol: String
    var createdAt: Date
    var deadline: Date?

    @Relationship(deleteRule: .nullify, inverse: \Expense.goal)
    var saves: [Expense] = []

    init(name: String, target: Double, symbol: String = "star", deadline: Date? = nil) {
        self.name = name
        self.target = target
        self.symbol = symbol
        self.createdAt = .now
        self.deadline = deadline
    }

    var saved: Double { saves.reduce(0) { $0 + $1.amount } }
    var progress: Double { target > 0 ? saved / target : 0 }
    var isDone: Bool { target > 0 && saved >= target }
    var remaining: Double { max(target - saved, 0) }

    /// What to put away each week to finish by the deadline.
    func weeklyNeeded(now: Date = .now) -> Double? {
        guard let deadline, !isDone else { return nil }
        let weeks = max(deadline.timeIntervalSince(now) / (7 * 86_400), 1)
        return remaining / weeks
    }

    /// When the goal finishes at the average weekly pace since it was created (nil until there's a save).
    func projectedFinish(now: Date = .now) -> Date? {
        guard !isDone, saved > 0 else { return nil }
        let weeks = max(now.timeIntervalSince(createdAt) / (7 * 86_400), 1)
        let perWeek = saved / weeks
        return now.addingTimeInterval(remaining / perWeek * 7 * 86_400)
    }

    static let symbols = ["star", "airplane", "car", "house", "shield", "gift", "graduationcap", "heart",
                          "gamecontroller", "laptopcomputer", "pawprint", "beach.umbrella"]
}

/// Works out the savings game from the store.
enum GameState {
    /// Every expense in a Savings budget counts as a save.
    static func saves(in budgets: [Budget]) -> [SaveEvent] {
        budgets.filter { $0.category.isSavings }
            .flatMap(\.expenses)
            .map { SaveEvent(date: $0.date, amount: $0.amount) }
    }

    /// Finished months (up to two years back) that had activity and stayed within plan.
    static func monthsOnPlan(budgets: [Budget], income: Double, now: Date = .now) -> Int {
        let cal = Calendar.current
        let start = ViewMonth.currentStart
        return (1...24).reduce(0) { count, back in
            guard let m = cal.date(byAdding: .month, value: -back, to: start) else { return count }
            let s = MonthSummary(budgets: budgets, income: income, month: m)
            return count + (s.hasActivity && !s.isOver ? 1 : 0)
        }
    }

    static func make(budgets: [Budget], goals: [SavingsGoal], income: Double, now: Date = .now) -> SaveGame {
        SaveGame(saves: saves(in: budgets),
                 monthsOnPlan: monthsOnPlan(budgets: budgets, income: income, now: now),
                 goalsSet: goals.count,
                 goalsDone: goals.filter(\.isDone).count,
                 now: now)
    }

    /// The budget saves go into, made on the spot if there isn't one yet.
    @MainActor
    static func savingsBudget(in context: ModelContext, budgets: [Budget]) -> Budget {
        if let existing = budgets.first(where: { $0.category.isSavings }) { return existing }
        let made = Budget(name: BudgetCategory.savings.title, category: .savings, limit: 0)
        context.insert(made)
        return made
    }
}
