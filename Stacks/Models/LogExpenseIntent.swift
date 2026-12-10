import AppIntents
import SwiftData

/// The one store the app, Siri and Shortcuts all share.
@MainActor
enum StacksStore {
    static let container: ModelContainer = {
        do {
            return try ModelContainer(for: Budget.self, Expense.self, RecurringExpense.self, Subcategory.self, SavingsGoal.self)
        } catch {
            fatalError("Could not open the Stacks store: \(error)")
        }
    }()
}

struct BudgetEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Budget"
    static let defaultQuery = BudgetQuery()

    var id: String
    var name: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }

    init(_ budget: Budget) {
        id = Self.id(for: budget)
        name = budget.name
    }

    static func id(for budget: Budget) -> String { String(budget.createdAt.timeIntervalSince1970) }
}

struct BudgetQuery: EntityQuery {
    @MainActor
    func entities(for identifiers: [String]) async throws -> [BudgetEntity] {
        allBudgets().filter { identifiers.contains(BudgetEntity.id(for: $0)) }.map(BudgetEntity.init)
    }

    @MainActor
    func suggestedEntities() async throws -> [BudgetEntity] {
        allBudgets().map(BudgetEntity.init)
    }

    @MainActor
    func allBudgets() -> [Budget] {
        let descriptor = FetchDescriptor<Budget>(sortBy: [SortDescriptor(\.createdAt)])
        return (try? StacksStore.container.mainContext.fetch(descriptor)) ?? []
    }
}

/// "Log $12 to Fun Money", from Siri, Shortcuts or the Action button, without opening the app.
struct LogExpenseIntent: AppIntent {
    static let title: LocalizedStringResource = "Log Expense"
    static let description = IntentDescription("Log spending to one of your Stacks budgets.")

    @Parameter(title: "Amount")
    var amount: Double

    @Parameter(title: "Budget")
    var budget: BudgetEntity

    @Parameter(title: "Name")
    var name: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Log \(\.$amount) to \(\.$budget)") {
            \.$name
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard amount > 0 else { throw $amount.needsValueError("How much did you spend?") }
        let context = StacksStore.container.mainContext
        guard let target = BudgetQuery().allBudgets().first(where: { BudgetEntity.id(for: $0) == budget.id }) else {
            throw $budget.needsValueError("Which budget?")
        }
        let title = (name ?? "").trimmingCharacters(in: .whitespaces)
        context.insert(Expense(title: title, amount: amount, date: .now, budget: target))
        try context.save()
        SnapshotWriter.refresh(context: context)
        BudgetAlerts.check(BudgetQuery().allBudgets())

        let left = target.limit - target.spent(in: .now)
        let status = target.category.isSavings
            ? "\(target.spent(in: .now).money) saved this month."
            : (left >= 0 ? "\(left.money) left this month." : "\(abs(left).money) over this month.")
        return .result(dialog: "Logged \(amount.money) to \(target.name). \(status)")
    }
}

struct StacksShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogExpenseIntent(),
            phrases: [
                "Log an expense in \(.applicationName)",
                "Log spending in \(.applicationName)",
                "Add an expense to \(.applicationName)",
            ],
            shortTitle: "Log Expense",
            systemImageName: "dollarsign.circle"
        )
    }
}
