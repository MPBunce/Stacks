import Foundation
import SwiftData

/// Tidies up after iCloud sync merges two devices' changes.
///
/// Each device makes repeating expenses and the Savings budget on its own. If two devices do that
/// before they've synced, both copies arrive. This keeps one of each. Safe to run any time.
enum SyncCleanup {
    @MainActor
    static func run(in context: ModelContext) {
        var changed = removeDuplicateOccurrences(in: context)
        changed = mergeSavingsBudgets(in: context) || changed
        if changed { try? context.save() }
    }

    /// Repeating expenses: the same occurrence (same item, same due date) made on two devices.
    @MainActor
    static func removeDuplicateOccurrences(in context: ModelContext) -> Bool {
        let made = FetchDescriptor<Expense>(predicate: #Predicate { $0.recurringKey != "" })
        guard let expenses = try? context.fetch(made), expenses.count > 1 else { return false }
        var seen = Set<String>(), removed = false
        // Keep the copy still in a budget, if one of them lost it.
        for e in expenses.sorted(by: { ($0.budget == nil ? 1 : 0) < ($1.budget == nil ? 1 : 0) }) {
            if seen.insert(e.recurringKey).inserted { continue }
            context.delete(e)
            removed = true
        }
        return removed
    }

    /// More than one Savings budget made on the spot: fold the newer ones into the oldest.
    /// Savings budgets the user made on purpose (renamed, or with their own name) are left alone.
    @MainActor
    static func mergeSavingsBudgets(in context: ModelContext) -> Bool {
        guard let budgets = try? context.fetch(FetchDescriptor<Budget>(sortBy: [SortDescriptor(\.createdAt)])) else { return false }
        let auto = budgets.filter { $0.category.isSavings && $0.name == BudgetCategory.savings.title }
        guard let keeper = auto.first, auto.count > 1 else { return false }
        for extra in auto.dropFirst() {
            if extra.limit > keeper.limit { keeper.setLimit(extra.limit) }
            extra.delete(movingEverythingTo: keeper, in: context)
        }
        return true
    }
}

extension Budget {
    /// Deletes this budget after moving its entries, repeating items and sub-budgets to `other`,
    /// so nothing the cascade delete covers (or the XP saves earned) goes with it.
    @MainActor
    func delete(movingEverythingTo other: Budget, in context: ModelContext) {
        for e in expenseList { e.budget = other }
        for r in recurringList { r.budget = other }
        for s in subcategoryList { s.budget = other }
        context.delete(self)
        try? context.save()
    }
}
