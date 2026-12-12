import SwiftData
import SwiftUI

/// Rename a budget or change its monthly limit.
struct EditBudgetView: View {
    let budget: Budget
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @AppStorage(IncomeStore.key) private var income: Double = 0
    @Query private var budgets: [Budget]
    @State private var name = ""
    @State private var limitText = ""

    private var limit: Double? { limitText.moneyValue }
    /// What the other budgets already take, to show what's left of income.
    private var others: Double { budgets.filter { $0 != budget }.reduce(0) { $0 + $1.limit } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                TitleText(text: "Edit budget", size: 26)
                Text("Name").font(Look.font(13)).foregroundStyle(Look.heading)
                InputField(placeholder: budget.category.title, text: $name)
                Text("Monthly limit").font(Look.font(13)).foregroundStyle(Look.heading)
                InputField(placeholder: "Monthly limit", text: $limitText, keyboard: .decimalPad)
                if let limit, income > 0 {
                    let left = income - others - limit
                    Text("That's \(Int((limit / income * 100).rounded()))% of your income. "
                         + (left >= 0 ? "\(left.money) left unassigned." : "\(abs(left).money) more than your income."))
                        .font(Look.font(12, weight: .semibold))
                        .foregroundStyle(left >= 0 ? Look.heading : Look.bad)
                }
                Button("Save") {
                    guard let limit, limit > 0 else { return }
                    let trimmed = name.trimmingCharacters(in: .whitespaces)
                    budget.name = trimmed.isEmpty ? budget.category.title : trimmed
                    budget.setLimit(limit)
                    try? context.save()
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled((limit ?? 0) <= 0)
            }
            .padding(16)
        }
        .onAppear {
            name = budget.name
            limitText = QuickAdd.text(for: budget.limit)
        }
    }
}

/// Change a repeating charge, pause it, or stop it.
struct EditRecurringView: View {
    let item: RecurringExpense
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Budget.createdAt) private var budgets: [Budget]
    @State private var title = ""
    @State private var amountText = ""
    @State private var noteText = ""
    @State private var frequency: RepeatFrequency = .monthly
    @State private var budget: Budget?
    @State private var paused = false

    private var amount: Double? { amountText.moneyValue }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                TitleText(text: "Edit repeat", size: 26)
                Text("Amount").font(Look.font(13)).foregroundStyle(Look.heading)
                InputField(placeholder: "0.00", text: $amountText, keyboard: .decimalPad)
                Text("Name").font(Look.font(13)).foregroundStyle(Look.heading)
                InputField(placeholder: "Rent, Netflix...", text: $title)
                Text("Note").font(Look.font(13)).foregroundStyle(Look.heading)
                InputField(placeholder: "Optional details", text: $noteText)

                Text("Budget").font(Look.font(13)).foregroundStyle(Look.heading)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(budgets) { b in
                            chip(b.name, on: budget == b, color: b.category.color) { budget = b }
                        }
                    }
                    .padding(.trailing, 4)
                }

                Text("Repeats").font(Look.font(13)).foregroundStyle(Look.heading)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(RepeatFrequency.allCases) { f in
                            chip(f.title, on: frequency == f) { frequency = f }
                        }
                    }
                    .padding(.trailing, 4)
                }

                HStack(spacing: 10) {
                    chip("Active", on: !paused) { paused = false }
                    chip("Paused", on: paused, color: Look.warn) { paused = true }
                }
                Text(paused
                     ? "Nothing is logged while paused. When you resume, it picks up from the next date."
                     : "Next: \(item.nextDue.formatted(date: .abbreviated, time: .omitted)). Changes apply from then on; past entries stay as they are.")
                    .font(Look.font(12, weight: .semibold))
                    .foregroundStyle(Look.heading)

                Button("Save") { save() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled((amount ?? 0) <= 0)
                Button("Stop repeating") {
                    item.deleteWithUndo(in: context)
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle(fill: Look.bad, textColor: .white))
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
        .onAppear {
            title = item.title
            amountText = QuickAdd.text(for: item.amount)
            noteText = item.note
            frequency = item.frequency
            budget = item.budget
            paused = item.isPaused
        }
    }

    private func save() {
        guard let amount, amount > 0 else { return }
        item.title = title.trimmingCharacters(in: .whitespaces)
        item.amount = amount
        item.note = noteText.trimmingCharacters(in: .whitespaces)
        if budget != item.budget {
            item.budget = budget
            item.subcategory = nil
        }
        item.change(to: frequency)
        item.setPaused(paused)
        try? context.save()
        RecurringEngine.process(in: context)
        dismiss()
    }

    private func chip(_ label: String, on: Bool, color: Color = Look.good, action: @escaping () -> Void) -> some View {
        Chip(label: label, on: on, color: color, action: action)
    }
}
