import Foundation
import SwiftData
import Testing
@testable import Stacks

@MainActor
struct ActivitySearchTests {
    @Test func searchesNameNoteBudgetAndAmount() throws {
        let container = try ModelContainer(for: Budget.self, Expense.self, RecurringExpense.self, Subcategory.self, SavingsGoal.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let ctx = ModelContext(container)
        let fun = Budget(name: "Fun money", category: .fun, limit: 300)
        let bills = Budget(name: "Expenses", category: .expenses, limit: 1500)
        ctx.insert(fun); ctx.insert(bills)
        let coffee = Expense(title: "Coffee", amount: 4.5, budget: fun, note: "with Sam")
        let rent = Expense(title: "Rent", amount: 1200, budget: bills)
        let old = Expense(title: "Coffee", amount: 5, date: .now.addingTimeInterval(-90 * 86_400), budget: fun)
        [coffee, rent, old].forEach(ctx.insert)
        let all = [coffee, rent, old]

        #expect(ActivitySearch.filter(all, query: "coffee", budget: nil, month: nil).count == 2)
        #expect(ActivitySearch.filter(all, query: "coffee", budget: nil, month: .now) == [coffee])
        #expect(ActivitySearch.filter(all, query: "sam", budget: nil, month: nil) == [coffee])
        #expect(ActivitySearch.filter(all, query: "4.50", budget: nil, month: nil) == [coffee])
        #expect(ActivitySearch.filter(all, query: "fun coffee", budget: nil, month: nil).count == 2)
        #expect(ActivitySearch.filter(all, query: "", budget: bills, month: nil) == [rent])
        #expect(ActivitySearch.filter(all, query: "rent", budget: fun, month: nil).isEmpty)
    }
}
