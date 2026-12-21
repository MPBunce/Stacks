import SwiftData
import SwiftUI

struct BudgetDetailView: View {
    let budget: Budget
    @Environment(\.viewMonth) private var month
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false
    @State private var showAddSub = false
    @State private var showEditBudget = false
    @State private var editingExpense: Expense?
    @Query(sort: \Subcategory.createdAt) private var allSubs: [Subcategory]
    @Query(sort: \Budget.createdAt) private var budgets: [Budget]
    private var subs: [Subcategory] { allSubs.filter { $0.budget == budget } }

    /// Another savings budget to hand this one's saves to, so deleting never erases save history.
    private var otherSavings: Budget? {
        budgets.first { $0 != budget && $0.category.isSavings }
    }
    /// The only savings budget holds all save history, XP and goal progress, so it stays.
    private var isLastSavings: Bool { budget.category.isSavings && otherSavings == nil }

    private var expenses: [Expense] {
        budget.expenseList.filter { $0.date.isInMonth(of: month) }.sorted { $0.date > $1.date }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                HStack {
                    BackButton()
                    Spacer()
                    Button("Edit") { showEditBudget = true }
                        .buttonStyle(SmallButtonStyle())
                        .accessibilityLabel("Edit budget")
                }
                Button { showEditBudget = true } label: { BudgetRow(budget: budget) }
                    .buttonStyle(.plain)

                HStack {
                    Text("Categories").font(Look.font(13)).foregroundStyle(Look.heading)
                    Spacer()
                    Button("+ Add") { showAddSub = true }
                        .buttonStyle(SmallButtonStyle())
                }
                if subs.isEmpty {
                    Text("Split \(budget.name) into smaller pieces, like \(Subcategory.suggestions(for: budget.category).prefix(2).joined(separator: " or ")).")
                        .font(Look.font(12, weight: .semibold))
                        .foregroundStyle(Look.heading)
                }
                ForEach(subs) { sub in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(sub.name).font(Look.font(14)).foregroundStyle(Look.ink)
                            Spacer()
                            Text(sub.limit > 0 ? "\(sub.spent(in: month).money) / \(sub.limit.money)" : sub.spent(in: month).money)
                                .font(Look.font(11, weight: .bold))
                                .foregroundStyle(sub.limit > 0 && sub.spent(in: month) > sub.limit ? Look.bad : Look.dim)
                            Button { sub.deleteWithUndo(in: context) } label: {
                                Image(systemName: "xmark").font(.system(size: 12, weight: .black)).foregroundStyle(Look.dim).padding(6).sentence()
                            }
                            .accessibilityLabel("Delete category")
                        }
                        if sub.limit > 0 { ProgressBar(progress: sub.spent(in: month) / sub.limit) }
                    }
                    .card(border: budget.category.color)
                }

                HStack {
                    Text("History · " + month.formatted(.dateTime.month(.abbreviated))).font(Look.font(13)).foregroundStyle(Look.heading)
                    Spacer()
                }
                if expenses.isEmpty {
                    Text("No spending this month. Nice.")
                        .font(Look.font(13, weight: .semibold))
                        .foregroundStyle(Look.heading)
                }
                ForEach(expenses) { expense in
                    Button { editingExpense = expense } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(expense.title.isEmpty ? "Expense" : expense.title)
                                .font(Look.font(14)).foregroundStyle(Look.ink)
                            Text(expense.date.formatted(date: .abbreviated, time: .omitted) + (expense.subcategory.map { " · " + $0.name } ?? ""))
                                .font(Look.font(10, weight: .semibold)).foregroundStyle(Look.dim)
                            if !expense.note.isEmpty {
                                Text(expense.note).font(Look.font(11, weight: .semibold)).foregroundStyle(Look.dim).lineLimit(2)
                            }
                        }
                        Spacer()
                        Text((budget.category.isSavings ? "+" : "-") + expense.amount.money)
                            .font(Look.font(14)).foregroundStyle(budget.category.isSavings ? Look.good : Look.bad)
                        Button { expense.deleteWithUndo(in: context) } label: {
                            Image(systemName: "xmark").font(.system(size: 12, weight: .black)).foregroundStyle(Look.dim)
                                .padding(8)
                        }
                        .accessibilityLabel("Delete expense")
                    }
                    .contentShape(Rectangle())
                    .card()
                    }
                    .buttonStyle(.plain)
                }

                if isLastSavings {
                    Text("This budget holds your save history, XP and goal progress, so it can't be deleted. You can change its target instead.")
                        .font(Look.font(12, weight: .medium)).foregroundStyle(Look.dim).sentence()
                        .padding(.top, 12)
                } else {
                    Button("Delete budget") { confirmDelete = true }
                        .buttonStyle(PrimaryButtonStyle(fill: Look.bad, textColor: .white))
                        .padding(.top, 12)
                }
            }
            .padding(16)
        }
        .background(StyleBackground())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showAddSub) {
            AddSubcategoryView(budget: budget).presentationBackground { StyleBackground() }.styled()
        }
        .sheet(isPresented: $showEditBudget) {
            EditBudgetView(budget: budget).presentationBackground { StyleBackground() }.styled()
        }
        .sheet(item: $editingExpense) { expense in
            AddEntryView(editing: expense).presentationBackground { StyleBackground() }.styled()
        }
        .confirmationDialog(budget.category.isSavings
                                ? "Delete this budget? Its saves move to \(otherSavings?.name ?? "your other savings budget"), so you keep your XP."
                                : "Delete this budget and its history?",
                            isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                if budget.category.isSavings, let keep = otherSavings {
                    budget.delete(movingEverythingTo: keep, in: context)
                } else {
                    context.delete(budget)
                }
                dismiss()
            }
        }
    }
}

// MARK: - Subcategories

struct AddSubcategoryView: View {
    let budget: Budget
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var limitText = ""
    @Query private var allSubs: [Subcategory]

    private var trimmed: String { name.trimmingCharacters(in: .whitespaces) }
    private var limit: Double { limitText.moneyValue ?? 0 }
    private var existing: Set<String> { Set(allSubs.filter { $0.budget == budget }.map { $0.name.lowercased() }) }
    private var suggestions: [String] {
        Subcategory.suggestions(for: budget.category).filter { !existing.contains($0.lowercased()) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                TitleText(text: "New category", size: 24)
                Text("Inside \(budget.name)").font(Look.font(13)).foregroundStyle(Look.heading)

                if !suggestions.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(suggestions, id: \.self) { s in
                                Chip(label: s, on: name == s) { name = s }
                            }
                        }
                        .padding(.trailing, 4)
                    }
                }
                InputField(placeholder: "Name", text: $name)
                Text("Monthly limit (optional)").font(Look.font(13)).foregroundStyle(Look.heading)
                InputField(placeholder: "No limit", text: $limitText, keyboard: .decimalPad)

                Button("Create") {
                    context.insert(Subcategory(name: trimmed, limit: limit, budget: budget))
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(trimmed.isEmpty || existing.contains(trimmed.lowercased()))
            }
            .padding(16)
        }
    }
}
