import SwiftData
import SwiftUI

/// Preview of a bank CSV before importing: where the spending goes and what's already in Stacks.
struct CSVImportView: View {
    let result: CSVImport.Result
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Budget.createdAt) private var budgets: [Budget]
    @Query private var existing: [Expense]
    @State private var target: Budget?
    @State private var done = false
    @State private var importedCount = 0

    private var spendBudgets: [Budget] { budgets.filter { !$0.category.isSavings } }

    /// Same day, amount and name as something already logged: probably imported before.
    private func isDuplicate(_ r: CSVImport.Row) -> Bool {
        existing.contains { e in
            abs(e.amount - r.amount) < 0.005 && Calendar.current.isDate(e.date, inSameDayAs: r.date)
                && e.title.lowercased() == r.title.lowercased()
        }
    }
    private var fresh: [CSVImport.Row] { result.spending.filter { !isDuplicate($0) } }
    private var duplicates: Int { result.spending.count - fresh.count }

    private func budget(for r: CSVImport.Row) -> Budget? {
        if let name = r.budgetName, let match = budgets.first(where: { $0.name.lowercased() == name.lowercased() }) {
            return match
        }
        return target
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                TitleText(text: "Import", size: 26)
                if done {
                    Text("Imported \(importedCount) entries. They're in their months on Today and Budgets.").font(Look.font(15)).foregroundStyle(Look.ink)
                } else {
                    summary
                    if fresh.isEmpty {
                        Text("Nothing new to import. Everything in this file is already in Stacks.")
                            .font(Look.font(13, weight: .medium)).foregroundStyle(Look.dim).sentence()
                    } else if !result.hasBudgetColumn || fresh.contains(where: { budget(for: $0) == nil && target == nil }) {
                        SectionLabel(text: "Put spending in")
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack {
                                ForEach(spendBudgets) { b in
                                    Chip(label: b.name, icon: b.category.icon, on: target == b, color: b.category.color) { target = b }
                                }
                            }
                        }
                    }
                    if !fresh.isEmpty { preview }
                }
                Button(done ? "Done" : fresh.isEmpty ? "Close" : "Import \(fresh.count) entries") {
                    if done || fresh.isEmpty { dismiss() } else { importRows() }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!done && fresh.contains { budget(for: $0) == nil })
            }
            .padding(16)
        }
        .onAppear { target = spendBudgets.first }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 6) {
            line("Spending found", "\(result.spending.count)")
            if duplicates > 0 { line("Already in Stacks", "\(duplicates), skipped") }
            let moneyIn = result.rows.count - result.spending.count
            if moneyIn > 0 { line("Money in (pay, refunds)", "\(moneyIn), not imported") }
            if result.skipped > 0 { line("Rows that couldn't be read", "\(result.skipped)") }
        }
        .card()
    }

    private var preview: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "Preview")
            ForEach(Array(fresh.prefix(25).enumerated()), id: \.offset) { _, r in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(r.title).font(Look.font(13)).foregroundStyle(Look.ink).lineLimit(1)
                        Text(r.date.formatted(date: .abbreviated, time: .omitted) + (budget(for: r).map { " · \($0.name)" } ?? ""))
                            .font(Look.font(11, weight: .medium)).foregroundStyle(Look.dim)
                    }
                    Spacer()
                    Text("-" + r.amount.money).font(Look.font(13)).foregroundStyle(Look.ink)
                }
            }
            if fresh.count > 25 {
                Text("and \(fresh.count - 25) more").font(Look.font(11, weight: .medium)).foregroundStyle(Look.dim)
            }
        }
        .card()
    }

    private func line(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(Look.font(13, weight: .medium)).foregroundStyle(Look.dim)
            Spacer()
            Text(value).font(Look.font(13)).foregroundStyle(Look.ink)
        }
    }

    private func importRows() {
        var count = 0
        for r in fresh {
            guard let b = budget(for: r) else { continue }
            context.insert(Expense(title: r.title, amount: r.amount, date: r.date, budget: b, note: r.note))
            count += 1
        }
        importedCount = count
        try? context.save()
        done = true
    }
}
