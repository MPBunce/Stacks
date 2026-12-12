import SwiftData
import SwiftUI


// MARK: - Templates

/// A split of monthly income across the three buckets, as whole percentages (sums to 100).
struct BudgetTemplate: Identifiable {
    let id = UUID()
    let name: String
    let blurb: String
    let items: [(BudgetCategory, Int)]

    static let all: [BudgetTemplate] = [
        BudgetTemplate(
            name: "Starter Quest",
            blurb: "The classic 50/30/20 split.",
            items: [(.expenses, 50), (.fun, 30), (.savings, 20)]
        ),
        BudgetTemplate(
            name: "Student Mode",
            blurb: "Tight budget, max XP.",
            items: [(.expenses, 65), (.fun, 20), (.savings, 15)]
        ),
        BudgetTemplate(
            name: "Hardcore Saver",
            blurb: "Big savings goal. No mercy.",
            items: [(.expenses, 50), (.fun, 10), (.savings, 40)]
        ),
    ]

    func limit(for percent: Int, income: Double) -> Double {
        (income * Double(percent) / 100).rounded()
    }

    func apply(in context: ModelContext, income: Double) {
        for (category, percent) in items {
            context.insert(Budget(name: category.title, category: category, limit: limit(for: percent, income: income)))
        }
    }
}

// MARK: - Month summary

extension BudgetCategory {
    /// Savings is a goal to fill, not spending that crumbles the tower.
    var isSavings: Bool { self == .savings }
}

/// One month's numbers the way the tower sees them: money put into Savings budgets counts as saved,
/// not spent, and the tower is measured against what's left to spend after the savings goal.
struct MonthSummary {
    let spending: Double
    let saved: Double
    let savingsGoal: Double
    /// Income minus the savings goal, or the non-savings limits added up when no income is set.
    let spendable: Double

    init(budgets: [Budget], income: Double, month: Date) {
        let spend = budgets.filter { !$0.category.isSavings }
        let save = budgets.filter { $0.category.isSavings }
        spending = spend.reduce(0) { $0 + $1.spent(in: month) }
        saved = save.reduce(0) { $0 + $1.spent(in: month) }
        (savingsGoal, spendable) = Self.plan(budgets: budgets, income: income, month: month)
    }

    /// The plan as it stood in `month`: that month's limits and income, not today's.
    /// `income` is the current income; earlier months look theirs up in ``IncomeStore``.
    static func plan(budgets: [Budget], income: Double, month: Date) -> (savingsGoal: Double, spendable: Double) {
        let pay = IncomeStore.income(in: month, current: income)
        var goal = 0.0, limits = 0.0
        for b in budgets {
            if b.category.isSavings { goal += b.limit(in: month) } else { limits += b.limit(in: month) }
        }
        return (goal, pay > 0 ? max(pay - goal, 0) : limits)
    }

    var remaining: Double { spendable - spending }
    var fraction: Double { spendable > 0 ? spending / spendable : 0 }
    var isOver: Bool { spendable > 0 && spending > spendable }
    var hasActivity: Bool { spending > 0 || saved > 0 }

    /// Ahead of (+) or behind (−) an even spread of the plan through the month, as of `date`.
    func pace(on date: Date = .now) -> Double {
        let cal = Calendar.current
        let days = cal.range(of: .day, in: .month, for: date)?.count ?? 30
        let day = cal.component(.day, from: date)
        return spendable * Double(day) / Double(days) - spending
    }

    /// Months in a row, ending the month before `month`, that had spending and stayed within plan.
    static func streak(budgets: [Budget], income: Double, before month: Date) -> Int {
        let cal = Calendar.current
        var count = 0
        for back in 1...24 {
            guard let m = cal.date(byAdding: .month, value: -back, to: month) else { break }
            let s = MonthSummary(budgets: budgets, income: income, month: m)
            guard s.hasActivity, !s.isOver else { break }
            count += 1
        }
        return count
    }
}
