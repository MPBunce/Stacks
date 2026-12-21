import SwiftData
import SwiftUI

/// Records a save (from the Add sheet, a skipped buy or a leftover sweep) and hands out what it earned.
@MainActor
enum SaveRecorder {
    static func record(_ amount: Double, goal: SavingsGoal?, note: String = "", date: Date = .now,
                       budgets: [Budget], goals: [SavingsGoal], income: Double, in context: ModelContext) {
        guard amount > 0 else { return }
        let savings = GameState.savingsBudget(in: context, budgets: budgets)
        let months = GameState.monthsOnPlan(budgets: budgets, income: income)
        let saves = GameState.saves(in: budgets)
        let doneBefore = goals.filter(\.isDone).count
        let finishes = goal.map { !$0.isDone && $0.saved + amount >= $0.target } ?? false
        let event = SaveEvent(date: date, amount: amount, skipped: note.hasPrefix(GameState.skipNote))
        let before = SaveGame(saves: saves, monthsOnPlan: months, goalsSet: goals.count, goalsDone: doneBefore,
                              currency: Currency.code)
        let after = SaveGame(saves: saves + [event], monthsOnPlan: months, goalsSet: goals.count,
                             goalsDone: doneBefore + (finishes ? 1 : 0), currency: Currency.code)
        context.insert(Expense(title: goal?.name ?? "Savings", amount: amount, date: date, budget: savings, note: note, goal: goal))
        try? context.save()
        RewardCenter.shared.award(before: before, after: after, goalDone: finishes ? goal?.name : nil)
    }
}
