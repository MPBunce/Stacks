import SwiftData
import SwiftUI

struct StatsView: View {
    @Query(sort: \Budget.createdAt) private var budgets: [Budget]
    @Query private var expenses: [Expense]
    @Environment(\.viewMonth) private var month
    @AppStorage(ViewMonth.storageKey) private var rawMonth: Double = 0
    @AppStorage(IncomeStore.key) private var income: Double = 0

    private struct MonthTotals { let start: Date; let spent: Double; let saved: Double }

    private func isSave(_ e: Expense) -> Bool { e.budget?.category.isSavings ?? false }

    /// Spent and saved for the last six months, oldest first, ending with the current month.
    private var lastSixMonths: [MonthTotals] {
        let cal = Calendar.current
        return (0..<6).reversed().compactMap { back in
            guard let start = cal.date(byAdding: .month, value: -back, to: ViewMonth.currentStart) else { return nil }
            let inMonth = expenses.filter { $0.date.isInMonth(of: start) }
            return MonthTotals(start: start,
                               spent: inMonth.filter { !isSave($0) }.reduce(0) { $0 + $1.amount },
                               saved: inMonth.filter(isSave).reduce(0) { $0 + $1.amount })
        }
    }

    /// Spending per day for the selected month.
    private var daily: [(day: Int, total: Double)] {
        let cal = Calendar.current
        let count = cal.range(of: .day, in: .month, for: month)?.count ?? 30
        var totals = Array(repeating: 0.0, count: count)
        for e in expenses where e.date.isInMonth(of: month) && !isSave(e) {
            let d = cal.component(.day, from: e.date)
            if d >= 1, d <= count { totals[d - 1] += e.amount }
        }
        return totals.enumerated().map { ($0.offset + 1, $0.element) }
    }

    private var byBudget: [(Budget, Double)] {
        budgets.filter { !$0.category.isSavings }
            .map { ($0, $0.spent(in: month)) }
            .filter { $0.1 > 0 }
            .sorted { $0.1 > $1.1 }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                MonthSwitcher()
                tiles
                trend
                dayChart
                breakdown
            }
            .padding(16)
        }
        .background(StyleBackground())
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: Tiles

    private var tiles: some View {
        let s = MonthSummary(budgets: budgets, income: income, month: month)
        let base = income > 0 ? income : s.spending + s.saved
        let rate = base > 0 ? s.saved / base : 0
        let best = lastSixMonths.filter { $0.saved > 0 }.max { $0.saved < $1.saved }
        return HStack(spacing: 10) {
            tile("Savings rate", "\(Int((rate * 100).rounded()))%")
            tile("Saved", s.saved.shortMoney)
            tile("Best month", best?.start.formatted(.dateTime.month(.abbreviated)) ?? "—")
        }
    }

    private func tile(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(Look.font(11, weight: .medium)).foregroundStyle(Look.dim).lineLimit(1).minimumScaleFactor(0.7)
            Text(value).font(Look.font(18)).foregroundStyle(Look.ink).lineLimit(1).minimumScaleFactor(0.6)
        }
        .card()
    }

    // MARK: Six-month trend

    private var trend: some View {
        let months = lastSixMonths
        let maxValue = max(months.map { $0.spent + $0.saved }.max() ?? 0, 1)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Last 6 months").font(Look.font(14)).foregroundStyle(Look.ink)
                Spacer()
                legend(Look.good, "Saved")
                legend(Look.accent, "Spent")
            }
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(months, id: \.start) { m in
                    let selected = m.start.isInMonth(of: month)
                    Button { rawMonth = ViewMonth.raw(for: m.start) } label: {
                        VStack(spacing: 2) {
                            bar(Look.good, m.saved / maxValue * 110)
                            bar(Look.accent.opacity(selected ? 1 : 0.55), m.spent / maxValue * 110)
                            Text(m.start.formatted(.dateTime.month(.abbreviated)))
                                .font(Look.font(10)).foregroundStyle(selected ? Look.heading : Look.dim)
                                .padding(.top, 4)
                        }
                        .frame(maxWidth: .infinity, alignment: .bottom)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(m.start.formatted(.dateTime.month(.wide))): spent \(m.spent.money), saved \(m.saved.money)")
                }
            }
            .frame(height: 150, alignment: .bottom)
        }
        .card()
    }

    private func bar(_ color: Color, _ height: Double) -> some View {
        RoundedRectangle(cornerRadius: min(Look.style.radius / 3, 4))
            .fill(color)
            .frame(height: height > 0 ? max(height, 4) : 0)
    }

    private func legend(_ color: Color, _ label: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 8, height: 8)
            Text(label).font(Look.font(10, weight: .medium)).foregroundStyle(Look.dim)
        }
    }

    // MARK: Daily spending

    private var dayChart: some View {
        let days = daily
        let maxValue = max(days.map(\.total).max() ?? 0, 1)
        let total = days.reduce(0) { $0 + $1.total }
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Spent by day").font(Look.font(14)).foregroundStyle(Look.ink)
                Spacer()
                Text(total.money).font(Look.font(14)).foregroundStyle(Look.dim)
            }
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(days, id: \.day) { d in
                    RoundedRectangle(cornerRadius: min(Look.style.radius / 4, 2))
                        .fill(d.total > 0 ? Look.accent : Look.dim.opacity(0.2))
                        .frame(height: max(d.total / maxValue * 100, d.total > 0 ? 5 : 2))
                        .frame(maxWidth: .infinity, alignment: .bottom)
                }
            }
            .frame(height: 110, alignment: .bottom)
            HStack {
                Text("1").font(Look.font(10)).foregroundStyle(Look.dim)
                Spacer()
                Text("\(days.count)").font(Look.font(10)).foregroundStyle(Look.dim)
            }
        }
        .card()
    }

    // MARK: Breakdown

    private var breakdown: some View {
        let rows = byBudget
        let maxValue = max(rows.map(\.1).max() ?? 0, 1)
        return VStack(alignment: .leading, spacing: 14) {
            Text("Where it went in " + month.formatted(.dateTime.month(.wide))).font(Look.font(14)).foregroundStyle(Look.ink)
            if rows.isEmpty {
                Text("Log some spending to see where your money goes.")
                    .font(Look.font(12, weight: .medium)).foregroundStyle(Look.dim).sentence()
            }
            ForEach(rows, id: \.0.persistentModelID) { budget, total in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: budget.category.icon).foregroundStyle(budget.category.color)
                        Text(budget.name).font(Look.font(13)).foregroundStyle(Look.ink)
                        Spacer()
                        Text(total.money).font(Look.font(13)).foregroundStyle(Look.ink)
                    }
                    ProgressBar(progress: total / maxValue, color: budget.category.color, height: 8)
                }
            }
        }
        .card()
    }
}
