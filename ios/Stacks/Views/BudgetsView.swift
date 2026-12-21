import SwiftData
import SwiftUI

struct BudgetRow: View {
    let budget: Budget
    @Environment(\.viewMonth) private var month

    var body: some View {
        content.accessibilityElement(children: .combine)
    }

    @ViewBuilder private var content: some View {
        if budget.category.isSavings { savingsBody } else { spendingBody }
    }

    /// Savings fills toward a goal: going past the limit is good news, not a warning.
    private var savingsBody: some View {
        let saved = budget.spent(in: month)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: budget.category.icon)
                    .foregroundStyle(budget.category.color)
                    .iconSlot(24)
                Text(budget.name).font(Look.font(15)).foregroundStyle(Look.ink)
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(saved >= budget.limit(in: month) ? "Goal met" : "\((budget.limit(in: month) - saved).money) to go")
                        .font(Look.font(13))
                        .foregroundStyle(Look.good)
                    Text("\(saved.money) of \(budget.limit(in: month).money) saved")
                        .font(Look.font(9, weight: .bold))
                        .foregroundStyle(Look.dim).sentence()
                }
                .minimumScaleFactor(0.7)
                .lineLimit(1)
            }
            ProgressBar(progress: min(budget.fractionSpent(in: month), 1), neutral: true)
        }
        .card(border: budget.category.color)
    }

    private var spendingBody: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: budget.category.icon)
                    .foregroundStyle(budget.category.color)
                    .iconSlot(24)
                Text(budget.name).font(Look.font(15)).foregroundStyle(Look.ink)
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(budget.fractionSpent(in: month) > 1
                         ? "\((budget.spent(in: month) - budget.limit(in: month)).money) over"
                         : "\((budget.limit(in: month) - budget.spent(in: month)).money) left")
                        .font(Look.font(13))
                        .foregroundStyle(budget.fractionSpent(in: month) > 1 ? Look.bad : (budget.fractionSpent(in: month) > 0.8 ? Look.warn : Look.good))
                    Text("\(budget.spent(in: month).money) of \(budget.limit(in: month).money)")
                        .font(Look.font(9, weight: .bold))
                        .foregroundStyle(Look.dim).sentence()
                }
                .minimumScaleFactor(0.7)
                .lineLimit(1)
            }
            ProgressBar(progress: budget.fractionSpent(in: month))
        }
        .card(border: budget.fractionSpent(in: month) > 1 ? Look.bad : budget.category.color)
    }
}

struct BudgetsView: View {
    @Query(sort: \Budget.createdAt) private var budgets: [Budget]
    @Query(sort: \RecurringExpense.startDate) private var recurring: [RecurringExpense]
    @Environment(\.modelContext) private var context
    @State private var showNew = false
    @State private var editingRecurring: RecurringExpense?

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                MonthSwitcher()
                IncomeCard()
                Button("+ New budget") { showNew = true }
                    .buttonStyle(PrimaryButtonStyle())

                if budgets.isEmpty {
                    Text("No budgets yet. Add one or pick a template!")
                        .font(Look.font(13, weight: .semibold))
                        .foregroundStyle(Look.heading)
                        .multilineTextAlignment(.center)
                        .padding(.top, 20)
                }
                ForEach(budgets) { budget in
                    NavigationLink(value: budget) { BudgetRow(budget: budget) }
                        .buttonStyle(.plain)
                }

                if !recurring.isEmpty {
                    HStack {
                        Text("Recurring").font(Look.font(13)).foregroundStyle(Look.heading)
                        Spacer()
                    }
                    .padding(.top, 8)
                    ForEach(recurring) { item in
                        Button { editingRecurring = item } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .foregroundStyle(item.budget?.category.color ?? Look.dim)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.title.isEmpty ? (item.budget?.name ?? "Recurring") : item.title)
                                    .font(Look.font(14)).foregroundStyle(Look.ink)
                                Text(item.isPaused
                                     ? "\(item.frequency.title) · paused"
                                     : "\(item.frequency.title) · next \(item.nextDue.formatted(date: .abbreviated, time: .omitted))")
                                    .font(Look.font(9, weight: .semibold)).foregroundStyle(item.isPaused ? Look.warn : Look.dim)
                            }
                            Spacer()
                            Text(item.amount.money).font(Look.font(13)).foregroundStyle(item.isPaused ? Look.dim : Look.bad)
                            Button { item.deleteWithUndo(in: context) } label: {
                                Image(systemName: "xmark").font(.system(size: 12, weight: .black)).foregroundStyle(Look.dim).padding(8)
                            }
                            .accessibilityLabel("Stop repeating")
                        }
                        .contentShape(Rectangle())
                        .card()
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(16)
        }
        .background(StyleBackground())
        .navigationDestination(for: Budget.self) { BudgetDetailView(budget: $0) }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showNew) {
            NewBudgetView().presentationBackground { StyleBackground() }.styled()
        }
        .sheet(item: $editingRecurring) { item in
            EditRecurringView(item: item).presentationBackground { StyleBackground() }.styled()
        }
    }
}

