import SwiftData
import SwiftUI

extension String {
    /// Parses typed money: "3200", "3,200.50", or a decimal-comma like "12,50".
    var moneyValue: Double? {
        var s = trimmingCharacters(in: .whitespaces)
        if s.contains(","), !s.contains(".") {
            let parts = s.split(separator: ",", omittingEmptySubsequences: false)
            s = (parts.count == 2 && parts[1].count <= 2)
                ? s.replacingOccurrences(of: ",", with: ".")
                : s.replacingOccurrences(of: ",", with: "")
        } else {
            s = s.replacingOccurrences(of: ",", with: "")
        }
        return Double(s)
    }
}

extension Double {
    /// "3200" or "3200.50" without currency symbols, for pre-filling a text field.
    var plainText: String {
        truncatingRemainder(dividingBy: 1) == 0 ? String(Int(self)) : String(format: "%.2f", self)
    }
}

/// Where the user's monthly income is stored. Budgets and the tower are measured against it.
enum IncomeStore {
    static let key = "monthlyIncome"
}

// MARK: - Editor

struct IncomeEditorView: View {
    @AppStorage(IncomeStore.key) private var income: Double = 0
    @Environment(\.dismiss) private var dismiss
    @Query private var budgets: [Budget]
    @State private var text = ""

    private var value: Double? {
        guard let v = text.moneyValue, v > 0 else { return nil }
        return v
    }

    /// Keeps each budget's share of income the same when income changes.
    private func rescaleBudgets(to newIncome: Double) {
        guard income > 0, newIncome != income else { return }
        let factor = newIncome / income
        for budget in budgets {
            budget.limit = (budget.limit * factor * 100).rounded() / 100
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            TitleText(text: "Monthly income", size: 24)
            Text("Your take-home pay each month. If you change it, your budgets scale to match.")
                .font(Look.font(12, weight: .semibold))
                .foregroundStyle(Look.heading)
            InputField(placeholder: "0.00", text: $text, keyboard: .decimalPad)
            Button("Save") {
                if let value {
                    rescaleBudgets(to: value)
                    income = value
                    dismiss()
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(value == nil)
            Spacer()
        }
        .padding(16)
        .onAppear { if income > 0 { text = income.plainText } }
    }
}

// MARK: - Card

/// Income plus how much of it the budgets have claimed, nudging toward every dollar having a job.
struct IncomeCard: View {
    @AppStorage(IncomeStore.key) private var income: Double = 0
    @Query private var budgets: [Budget]
    @Environment(\.modelContext) private var context
    @State private var showEditor = false

    private var allocated: Double { budgets.reduce(0) { $0 + $1.limit } }
    private var unassigned: Double { income - allocated }

    /// Zero-based budgeting: income minus budgets should come to zero.
    @ViewBuilder private var everyDollar: some View {
        if unassigned >= 1 {
            VStack(alignment: .leading, spacing: 8) {
                Text("\(unassigned.money) doesn't have a job yet. Give every dollar one, and saving it earns XP.")
                    .font(Look.font(12, weight: .medium)).foregroundStyle(Look.ink)
                Button("Give it to Savings") {
                    let savings = GameState.savingsBudget(in: context, budgets: budgets)
                    savings.limit += unassigned
                    try? context.save()
                }
                .buttonStyle(SmallButtonStyle())
            }
            .padding(.top, 4)
        } else if unassigned <= -1 {
            Text("Your budgets plan for more than you earn. Lower one until this is back to zero.")
                .font(Look.font(12, weight: .medium)).foregroundStyle(Look.bad)
        } else {
            Label("Every dollar has a job", systemImage: "checkmark.circle.fill")
                .font(Look.font(12)).foregroundStyle(Look.good)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Monthly income").font(Look.font(12)).foregroundStyle(Look.dim)
                Spacer()
                Button(income > 0 ? "Edit" : "Set") { showEditor = true }
                    .buttonStyle(SmallButtonStyle())
            }
            Text(income > 0 ? income.money : "Not set yet")
                .font(Look.font(26))
                .foregroundStyle(income > 0 ? Look.good : Look.dim)
                .minimumScaleFactor(0.6)
                .lineLimit(1)

            if income > 0 {
                ProgressBar(progress: allocated / income, neutral: true)
                HStack {
                    Text("Allocated \(allocated.money)")
                        .foregroundStyle(Look.dim)
                    Spacer()
                    if unassigned >= 0 {
                        Text("Unassigned \(unassigned.money)").foregroundStyle(Look.good)
                    } else {
                        Text("Over by \(abs(unassigned).money)").foregroundStyle(Look.bad)
                    }
                }
                .font(Look.font(10))
                everyDollar
            } else {
                Text("Set your income and Stacks will size your budgets from it.")
                    .font(Look.font(12, weight: .semibold))
                    .foregroundStyle(Look.dim)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .sheet(isPresented: $showEditor) {
            IncomeEditorView()
                .presentationDetents([.medium])
                .presentationBackground { StyleBackground() }.styled()
        }
    }
}
