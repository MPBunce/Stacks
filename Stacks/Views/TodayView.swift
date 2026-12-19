import SwiftData
import SwiftUI

/// Home: what's left to spend this month, your save streak, budgets at a glance and recent spending.
struct TodayView: View {
    var openSave: () -> Void = {}

    @Query(sort: \Budget.createdAt) private var budgets: [Budget]
    @Query(sort: \Expense.date, order: .reverse) private var allExpenses: [Expense]
    @Query private var goals: [SavingsGoal]
    @Environment(\.modelContext) private var context
    @Environment(\.viewMonth) private var month
    @AppStorage(IncomeStore.key) private var income: Double = 0
    @State private var showCheck = DemoData.impulsePrice != nil
    @State private var incomeText = ""
    @State private var editingExpense: Expense?

    private var isCurrentMonth: Bool { ViewMonth.isCurrent(month) }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                if budgets.isEmpty {
                    emptyState
                } else {
                    MonthSwitcher()
                    if isCurrentMonth { MonthlyRecap() }
                    HeroCard(summary: MonthSummary(budgets: budgets, income: income, month: month))
                    if isCurrentMonth { streakStrip; impulseButton }
                    budgetList
                    recentPanel
                }
            }
            .padding(16)
        }
        .background(StyleBackground())
        .navigationDestination(for: Budget.self) { BudgetDetailView(budget: $0) }
        .navigationDestination(for: ActivityRoute.self) { _ in ActivityView() }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showCheck) {
            ImpulseCheckView().presentationBackground { StyleBackground() }.styled()
        }
        .sheet(item: $editingExpense) { expense in
            AddEntryView(editing: expense).presentationBackground { StyleBackground() }.styled()
        }
    }

    private var impulseButton: some View {
        Button { showCheck = true } label: {
            Label("Should I buy it?", systemImage: "questionmark.bubble")
                .font(Look.font(14)).foregroundStyle(Look.accentOnBg)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .card()
        }
        .buttonStyle(.plain)
    }

    /// Streak and level in one tap-through line to the Save tab.
    private var streakStrip: some View {
        let g = GameState.make(budgets: budgets, goals: goals, income: income)
        return Button(action: openSave) {
            HStack(spacing: 12) {
                Image(systemName: g.streak > 0 ? "flame.fill" : "flame")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(g.streak > 0 ? Look.warn : Look.dim)
                VStack(alignment: .leading, spacing: 2) {
                    Text(g.streak > 0 ? "\(g.streak)-week save streak" : "Start a save streak")
                        .font(Look.font(14)).foregroundStyle(Look.ink)
                    Text(g.savedThisWeek ? "Saved this week" : "Save anything by Sunday")
                        .font(Look.font(12, weight: .medium)).foregroundStyle(Look.dim)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Lv \(g.level)").font(Look.font(14)).foregroundStyle(Look.accentOnBg)
                    Text(g.total.shortMoney).font(Look.font(11, weight: .medium)).foregroundStyle(Look.dim)
                }
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(Look.dim)
            }
            .card(border: g.savedThisWeek ? Look.good : nil)
        }
        .buttonStyle(.plain)
    }

    private var budgetList: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: "Budgets")
            VStack(spacing: 14) {
                ForEach(budgets) { budget in
                    NavigationLink(value: budget) { BudgetMiniRow(budget: budget) }.buttonStyle(.plain)
                }
            }
            .card()
        }
    }

    private var recentPanel: some View {
        let recent = Array(allExpenses.filter { $0.date.isInMonth(of: month) }.prefix(4))
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionLabel(text: "Recent")
                Spacer()
                if !recent.isEmpty {
                    NavigationLink(value: ActivityRoute()) {
                        HStack(spacing: 4) {
                            Text("See all")
                            Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold))
                        }
                        .font(Look.font(12)).foregroundStyle(Look.accentOnBg)
                    }
                    .accessibilityLabel("See all activity")
                }
            }
            VStack(alignment: .leading, spacing: 12) {
                if recent.isEmpty {
                    Text(isCurrentMonth ? "Nothing logged yet. Tap + to add spending." : "Nothing logged this month.")
                        .font(Look.font(12, weight: .medium)).foregroundStyle(Look.dim).sentence()
                }
                ForEach(recent) { e in
                    Button { editingExpense = e } label: { ExpenseLine(expense: e) }.buttonStyle(.plain)
                }
            }
            .card()
        }
    }

    private var newIncome: Double? { incomeText.moneyValue.flatMap { $0 > 0 ? $0 : nil } }

    private var emptyState: some View {
        VStack(spacing: 16) {
            if Look.style.hasMascot {
                PixelSprite(rows: Mascot.current.rows(.happy), palette: Mascot.current.palette()).frame(width: 96)
            } else {
                VaultArt(level: 1, progress: 0.3, goals: []).frame(height: 120)
            }
            Text("Let's get stacking").font(Look.font(22)).foregroundStyle(Look.heading)
            Text(income > 0
                 ? "Start with a simple plan. You can change it any time in Budgets."
                 : "Enter your monthly take-home pay and Stacks splits it into bills, fun money and savings.")
                .font(Look.font(13, weight: .medium)).foregroundStyle(Look.dim).sentence()
                .multilineTextAlignment(.center)
            if income <= 0 {
                InputField(placeholder: "Monthly income, e.g. \(3200.0.shortMoney)", text: $incomeText, keyboard: .decimalPad)
                Text("A rough number is fine. You can change it any time.")
                    .font(Look.font(12, weight: .medium)).foregroundStyle(Look.dim).sentence()
                    .multilineTextAlignment(.center)
            }
            Button("Start") {
                let amount = income > 0 ? income : (newIncome ?? 0)
                guard amount > 0 else { return }
                income = amount
                BudgetTemplate.all[0].apply(in: context, income: amount)
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(income <= 0 && newIncome == nil)
        }
        .frame(maxWidth: .infinity)
        .card()
    }
}

/// One expense or save: name, date and budget on the left, amount on the right.
struct ExpenseLine: View {
    let expense: Expense
    /// Off where the row already sits under its day's heading.
    var showDate = true

    var body: some View {
        content.accessibilityElement(children: .combine)
    }

    @ViewBuilder private var content: some View {
        let saves = expense.budget?.category.isSavings ?? false
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(expense.title.isEmpty ? (expense.budget?.name ?? "Expense") : expense.title)
                    .font(Look.font(14)).foregroundStyle(Look.ink).lineLimit(1)
                Text([showDate ? expense.date.formatted(.dateTime.month(.abbreviated).day()) : nil, expense.budget?.name]
                    .compactMap { $0 }.joined(separator: " · "))
                    .font(Look.font(11, weight: .medium)).foregroundStyle(Look.dim).lineLimit(1)
            }
            Spacer()
            Text((saves ? "+" : "−") + expense.amount.money)
                .font(Look.font(14)).foregroundStyle(saves ? Look.good : Look.ink)
        }
        .contentShape(Rectangle())
    }
}
