import Foundation
import SwiftData
import WidgetKit

/// Pushes the current numbers to the widgets through the shared app group.
enum SnapshotWriter {
    static func write(budgets: [Budget], expenses: [Expense], income: Double, game: SaveGame) {
        let d = UserDefaults.standard
        let cal = Calendar.current
        let items = budgets.map { budget in
            let spent = expenses
                .filter { $0.budget == budget && cal.isDate($0.date, equalTo: .now, toGranularity: .month) }
                .reduce(0) { $0 + $1.amount }
            return WidgetSnapshot.Item(name: budget.name, spent: spent, limit: budget.limit, isSavings: budget.category.isSavings)
        }
        WidgetSnapshot(theme: d.string(forKey: Theme.storageKey) ?? Theme.neon.rawValue,
                       mascot: d.string(forKey: Mascot.storageKey) ?? Mascot.coin.rawValue,
                       income: income,
                       currency: d.string(forKey: Currency.storageKey) ?? Currency.code,
                       items: items,
                       style: d.string(forKey: AppStyle.storageKey) ?? AppStyle.pixel.rawValue,
                       level: game.level, streak: game.streak, totalSaved: game.total).save()
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Re-writes the snapshot from the store, for code outside the app's views (Siri, Shortcuts).
    @MainActor
    static func refresh(context: ModelContext) {
        let budgets = (try? context.fetch(FetchDescriptor<Budget>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
        let expenses = (try? context.fetch(FetchDescriptor<Expense>())) ?? []
        let goals = (try? context.fetch(FetchDescriptor<SavingsGoal>())) ?? []
        let income = UserDefaults.standard.double(forKey: IncomeStore.key)
        write(budgets: budgets, expenses: expenses, income: income,
              game: GameState.make(budgets: budgets, goals: goals, income: income))
    }
}
