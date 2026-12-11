import SwiftData
import SwiftUI

/// Something to save toward, like a trip or an emergency fund. Saves count toward it when they're tagged with it.
@Model
final class SavingsGoal {
    var name: String = ""
    var target: Double = 0
    var symbol: String = "star"
    var createdAt: Date = Date.now
    var deadline: Date?
    /// A debt to pay down instead of a pot to fill. `target` is the balance owed when it was added.
    var isDebt: Bool = false
    /// Yearly interest rate in percent, for debts. Used to pick the payoff order and show interest cost.
    var apr: Double = 0

    @Relationship(deleteRule: .nullify, inverse: \Expense.goal)
    var saves: [Expense]? = []
    var saveList: [Expense] { saves ?? [] }

    init(name: String, target: Double, symbol: String = "star", deadline: Date? = nil) {
        self.name = name
        self.target = target
        self.symbol = symbol
        self.createdAt = .now
        self.deadline = deadline
    }

    var saved: Double { saveList.reduce(0) { $0 + $1.amount } }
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
            .flatMap(\.expenseList)
            .map { SaveEvent(date: $0.date, amount: $0.amount, skipped: $0.note.hasPrefix(skipNote)) }
    }

    /// Notes on saves made by skipping a buy in the "Should I buy it?" check start with this.
    static let skipNote = "Skipped:"

    /// Finished months (up to two years back) that had activity and stayed within plan.
    /// One pass over the history: the plan (what's spendable) is the same every month,
    /// so each month only needs its spending and saving totals.
    static func monthsOnPlan(budgets: [Budget], income: Double, now: Date = .now) -> Int {
        let cal = Calendar.current
        let thisMonth = ViewMonth.currentStart
        guard let earliest = cal.date(byAdding: .month, value: -24, to: thisMonth) else { return 0 }
        // Same rule as MonthSummary.spendable.
        let savingsGoal = budgets.filter(\.category.isSavings).reduce(0) { $0 + $1.limit }
        let spendable = income > 0 ? max(income - savingsGoal, 0)
            : budgets.filter { !$0.category.isSavings }.reduce(0) { $0 + $1.limit }

        var spent: [Date: Double] = [:], saved: [Date: Double] = [:]
        for budget in budgets {
            for e in budget.expenseList where e.date >= earliest && e.date < thisMonth {
                guard let m = cal.dateInterval(of: .month, for: e.date)?.start else { continue }
                if budget.category.isSavings { saved[m, default: 0] += e.amount } else { spent[m, default: 0] += e.amount }
            }
        }
        let months = Set(spent.keys).union(saved.keys)
        return months.filter { m in
            let spending = spent[m] ?? 0
            let active = spending > 0 || (saved[m] ?? 0) > 0
            return active && !(spendable > 0 && spending > spendable)
        }.count
    }

    /// The last game worked out, and what it was worked out from. Today, Save, the header and
    /// the widget writer all ask for it, often on every redraw; this keeps that to one real pass.
    private static var cache: (key: [Double], game: SaveGame)?

    static func make(budgets: [Budget], goals: [SavingsGoal], income: Double, now: Date = .now) -> SaveGame {
        let cal = Calendar.current
        var count = 0.0, sum = 0.0, dates = 0.0
        for b in budgets {
            for e in b.expenseList {
                count += 1; sum += e.amount * (b.category.isSavings ? 1 : -1); dates += e.date.timeIntervalSinceReferenceDate
            }
        }
        let key = [count, sum, dates, Double(budgets.count), budgets.reduce(0) { $0 + $1.limit }, income,
                   Double(goals.count), Double(goals.filter(\.isDone).count),
                   cal.dateInterval(of: .weekOfYear, for: now)?.start.timeIntervalSinceReferenceDate ?? 0,
                   ViewMonth.currentStart.timeIntervalSinceReferenceDate, Double(Currency.code.hashValue)]
        if let cache, cache.key == key { return cache.game }

        let game = SaveGame(saves: saves(in: budgets),
                            monthsOnPlan: monthsOnPlan(budgets: budgets, income: income, now: now),
                            goalsSet: goals.count,
                            goalsDone: goals.filter(\.isDone).count,
                            currency: Currency.code,
                            now: now)
        cache = (key, game)
        return game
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
