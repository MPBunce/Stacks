import SwiftData
import SwiftUI

/// Matching for the Activity search: every word has to appear in the name, note, budget,
/// sub-budget or amount, so "coffee 4.50" or "groceries costco" narrow things down.
enum ActivitySearch {
    static func matches(_ expense: Expense, query: String) -> Bool {
        let words = query.lowercased().split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return true }
        let haystack = [
            expense.title, expense.note,
            expense.budget?.name ?? "", expense.subcategory?.name ?? "",
            String(format: "%.2f", expense.amount), expense.amount.money,
        ].joined(separator: " ").lowercased()
        return words.allSatisfy { haystack.contains($0) }
    }

    static func filter(_ expenses: [Expense], query: String, budget: Budget?, month: Date?) -> [Expense] {
        expenses.filter { e in
            (budget == nil || e.budget == budget)
                && (month.map { e.date.isInMonth(of: $0) } ?? true)
                && matches(e, query: query)
        }
    }
}

/// Every expense and save, newest first, with search and a budget filter. Opened from
/// "See all" under Recent on Today.
struct ActivityRoute: Hashable {}

struct ActivityView: View {
    @Query(sort: \Expense.date, order: .reverse) private var allExpenses: [Expense]
    @Query(sort: \Budget.createdAt) private var budgets: [Budget]
    @Environment(\.modelContext) private var context
    @Environment(\.viewMonth) private var month

    @State private var query = ""
    @State private var budget: Budget?
    @State private var allTime = false
    @State private var editingExpense: Expense?

    private var results: [Expense] {
        ActivitySearch.filter(allExpenses, query: query, budget: budget, month: allTime ? nil : month)
    }

    /// Results grouped by day, newest day first.
    private var days: [(day: Date, items: [Expense])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: results) { calendar.startOfDay(for: $0.date) }
        return grouped.keys.sorted(by: >).map { ($0, grouped[$0]!) }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                HStack {
                    BackButton()
                    Spacer()
                }
                Text("Activity").font(Look.font(24)).foregroundStyle(Look.heading)

                InputField(placeholder: "Search name, note or amount", text: $query)
                    .submitLabel(.search)
                    .autocorrectionDisabled()

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Chip(label: month.formatted(.dateTime.month(.wide)), on: !allTime) { allTime = false }
                        Chip(label: "All time", on: allTime) { allTime = true }
                        Divider().frame(height: 20)
                        Chip(label: "All budgets", on: budget == nil) { budget = nil }
                        ForEach(budgets) { b in
                            Chip(label: b.name, icon: b.category.icon, on: budget == b) { budget = budget == b ? nil : b }
                        }
                    }
                    .padding(.vertical, 2)
                }

                summary

                if results.isEmpty {
                    Text(query.isEmpty ? "Nothing logged here yet." : "No matches. Try fewer words, or All time.")
                        .font(Look.font(13, weight: .medium)).foregroundStyle(Look.dim)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 24)
                }

                ForEach(days, id: \.day) { group in
                    VStack(alignment: .leading, spacing: 8) {
                        SectionLabel(text: dayTitle(group.day))
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(group.items) { e in
                                Button { editingExpense = e } label: { ExpenseLine(expense: e, showDate: false) }
                                    .buttonStyle(.plain)
                                    .contextMenu {
                                        Button("Edit", systemImage: "pencil") { editingExpense = e }
                                        Button("Delete", systemImage: "trash", role: .destructive) {
                                            e.deleteWithUndo(in: context)
                                        }
                                    }
                            }
                        }
                        .card()
                    }
                }
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.immediately)
        .background(StyleBackground())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $editingExpense) { expense in
            AddEntryView(editing: expense).presentationBackground { StyleBackground() }.styled()
        }
    }

    /// Count, spending and saving for whatever's showing.
    private var summary: some View {
        let saves = results.filter { $0.budget?.category.isSavings ?? false }
        let spent = results.reduce(0) { $0 + $1.amount } - saves.reduce(0) { $0 + $1.amount }
        let saved = saves.reduce(0) { $0 + $1.amount }
        var parts = ["\(results.count) \(results.count == 1 ? "entry" : "entries")"]
        if spent > 0 { parts.append(spent.money + " spent") }
        if saved > 0 { parts.append(saved.money + " saved") }
        return Text(parts.joined(separator: " · "))
            .font(Look.font(12, weight: .medium)).foregroundStyle(Look.dim)
            .accessibilityLabel(parts.joined(separator: ", "))
    }

    private func dayTitle(_ day: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(day) { return "Today" }
        if calendar.isDateInYesterday(day) { return "Yesterday" }
        let sameYear = calendar.isDate(day, equalTo: .now, toGranularity: .year)
        return sameYear
            ? day.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())
            : day.formatted(.dateTime.month(.abbreviated).day().year())
    }
}
