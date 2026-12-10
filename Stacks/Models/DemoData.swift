import Foundation
import SwiftData

/// Fills an empty store with sample spending. Only runs when the app is launched with STACKS_DEMO=1
/// (used to capture App Store screenshots); normal users never hit this.
enum DemoData {
    /// Debug builds can open on another tab with STACKS_TAB=save|budgets|stats (for screenshots).
    /// Debug builds open Settings on launch with STACKS_SHEET=settings (for screenshots).
    static var opensSettings: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["STACKS_SHEET"] == "settings"
        #else
        return false
        #endif
    }

    static var startTab: AppTab {
        #if DEBUG
        switch ProcessInfo.processInfo.environment["STACKS_TAB"] {
        case "save": return .save
        case "budgets": return .budgets
        case "stats": return .stats
        default: return .today
        }
        #else
        return .today
        #endif
    }

    static func seedIfRequested(in context: ModelContext) {
        guard ProcessInfo.processInfo.environment["STACKS_DEMO"] == "1" else { return }
        let existing = (try? context.fetchCount(FetchDescriptor<Budget>())) ?? 0
        guard existing == 0 else { return }
        let income = 3200.0
        UserDefaults.standard.set(income, forKey: IncomeStore.key)
        BudgetTemplate.all[0].apply(in: context, income: income)
        let budgets = (try? context.fetch(FetchDescriptor<Budget>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
        func b(_ c: BudgetCategory) -> Budget? { budgets.first { $0.category == c } }
        let cal = Calendar.current
        func day(_ ago: Int) -> Date { cal.date(byAdding: .day, value: -ago, to: .now) ?? .now }
        let items: [(String, Double, Int, BudgetCategory, String)] = [
            ("Rent", 980, 6, .expenses, "Due on the 1st"),
            ("Groceries", 142.30, 5, .expenses, "Weekly shop"),
            ("Electric", 64.20, 4, .expenses, ""),
            ("Gas", 48, 3, .expenses, ""),
            ("Phone", 55, 2, .expenses, ""),
            ("Games", 59.99, 3, .fun, "New release"),
            ("Dinner out", 62.40, 2, .fun, "With friends"),
            ("Coffee", 18.50, 1, .fun, ""),
        ]
        // Earlier months, so the month switcher and trend chart have something to show.
        let older: [(String, Double, Int, BudgetCategory)] = [
            ("Rent", 980, 35, .expenses), ("Groceries", 410, 40, .expenses), ("Concert", 120, 45, .fun),
            ("Rent", 980, 66, .expenses), ("Groceries", 380, 70, .expenses), ("Dinner out", 95, 62, .fun),
            ("Rent", 980, 97, .expenses), ("Groceries", 420, 100, .expenses), ("Games", 70, 95, .fun),
        ]
        for (name, amount, ago, cat) in older {
            context.insert(Expense(title: name, amount: amount, date: day(ago), budget: b(cat)))
        }
        for (name, amount, ago, cat, note) in items {
            context.insert(Expense(title: name, amount: amount, date: day(ago), budget: b(cat), note: note))
        }
        // Goals and a run of weekly saves, so the Save tab shows a streak, a level and some badges.
        let trip = SavingsGoal(name: "Japan trip", target: 2000, symbol: "airplane",
                               deadline: cal.date(byAdding: .month, value: 5, to: .now))
        let rainy = SavingsGoal(name: "Emergency fund", target: 3000, symbol: "shield")
        trip.createdAt = day(120)
        rainy.createdAt = day(120)
        context.insert(trip)
        context.insert(rainy)
        let saves: [(Double, Int, SavingsGoal?)] = [
            (50, 0, trip), (100, 7, trip), (150, 9, rainy), (40, 14, trip), (200, 21, rainy), (300, 28, trip),
            (75, 35, nil), (250, 38, rainy), (150, 49, trip), (400, 63, rainy), (300, 70, trip), (500, 91, rainy),
        ]
        for (amount, ago, goal) in saves {
            context.insert(Expense(title: goal?.name ?? "Savings", amount: amount, date: day(ago), budget: b(.savings), goal: goal))
        }
    }
}
