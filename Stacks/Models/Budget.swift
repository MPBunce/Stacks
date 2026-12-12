import SwiftData
import SwiftUI

/// The three default buckets every budget falls into.
enum BudgetCategory: String, CaseIterable, Identifiable {
    case expenses, fun, savings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .expenses: "Expenses"
        case .fun: "Fun money"
        case .savings: "Savings"
        }
    }

    var icon: String {
        switch self {
        case .expenses: "house.fill"
        case .fun: "gamecontroller.fill"
        case .savings: "banknote.fill"
        }
    }

    var color: Color {
        switch self {
        case .expenses: Color(red: 0.35, green: 0.45, blue: 0.85)
        case .fun: Color(red: 0.65, green: 0.30, blue: 0.80)
        case .savings: Look.good
        }
    }
}

@Model
final class Budget {
    // Every stored field has a default: iCloud sync (CloudKit) requires it.
    var name: String = ""
    var categoryRaw: String = "expenses"
    /// The limit from this month on. Past months: see `limit(in:)` and `limitLog`.
    var limit: Double = 0
    /// Earlier limits by month (``PlanHistory`` text). Empty until the limit is first changed.
    var limitLog: String = ""
    var createdAt: Date = Date.now

    @Relationship(deleteRule: .cascade, inverse: \Expense.budget)
    var expenses: [Expense]? = []

    @Relationship(deleteRule: .cascade, inverse: \RecurringExpense.budget)
    var recurring: [RecurringExpense]? = []

    @Relationship(deleteRule: .cascade, inverse: \Subcategory.budget)
    var subcategories: [Subcategory]? = []

    // CloudKit needs the stored lists optional; read them through these.
    var expenseList: [Expense] { expenses ?? [] }
    var recurringList: [RecurringExpense] { recurring ?? [] }
    var subcategoryList: [Subcategory] { subcategories ?? [] }

    var sortedSubcategories: [Subcategory] { subcategoryList.sorted { $0.createdAt < $1.createdAt } }

    init(name: String, category: BudgetCategory, limit: Double) {
        self.name = name
        self.categoryRaw = category.rawValue
        self.limit = limit
        self.createdAt = .now
    }

    var category: BudgetCategory { BudgetCategory(rawValue: categoryRaw) ?? .expenses }

    func spent(in month: Date) -> Double {
        expenseList.filter { $0.date.isInMonth(of: month) }.reduce(0) { $0 + $1.amount }
    }

    var spentThisMonth: Double { spent(in: .now) }

    func fractionSpent(in month: Date) -> Double {
        let cap = limit(in: month)
        return cap > 0 ? spent(in: month) / cap : 0
    }
}

@Model
final class Expense {
    var title: String = ""
    var amount: Double = 0
    var date: Date = Date.now
    var budget: Budget?
    var subcategory: Subcategory?
    var note: String = ""
    /// The savings goal this save went toward, if any.
    var goal: SavingsGoal?
    /// Set on entries a repeating expense made: which item and which occurrence.
    /// Two devices can both make the same occurrence before they sync; ``SyncCleanup`` keeps one.
    var recurringKey: String = ""

    init(title: String, amount: Double, date: Date = .now, budget: Budget?, subcategory: Subcategory? = nil, note: String = "", goal: SavingsGoal? = nil) {
        self.note = note
        self.goal = goal
        self.title = title
        self.amount = amount
        self.date = date
        self.budget = budget
        self.subcategory = subcategory
    }
}

/// A slice of a budget, like "Emergency" or "Investments" inside Savings. `limit` of 0 means no cap.
@Model
final class Subcategory {
    var name: String = ""
    var limit: Double = 0
    var createdAt: Date = Date.now
    var budget: Budget?

    @Relationship(deleteRule: .nullify, inverse: \Expense.subcategory)
    var expenses: [Expense]? = []

    @Relationship(deleteRule: .nullify, inverse: \RecurringExpense.subcategory)
    var recurring: [RecurringExpense]? = []

    var expenseList: [Expense] { expenses ?? [] }
    var recurringList: [RecurringExpense] { recurring ?? [] }

    init(name: String, limit: Double = 0, budget: Budget?) {
        self.name = name
        self.limit = limit
        self.createdAt = .now
        self.budget = budget
    }

    func spent(in month: Date) -> Double {
        expenseList.filter { $0.date.isInMonth(of: month) }.reduce(0) { $0 + $1.amount }
    }

    static func suggestions(for category: BudgetCategory) -> [String] {
        switch category {
        case .expenses: ["Rent", "Groceries", "Bills", "Transport"]
        case .fun: ["Eating Out", "Games", "Hobbies", "Trips"]
        case .savings: ["Emergency", "Investments", "Goals", "Retirement"]
        }
    }
}

// MARK: - Recurring
