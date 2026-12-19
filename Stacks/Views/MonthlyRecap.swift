import SwiftData
import SwiftUI

/// In the first week of a month: how last month went, the streak of months on plan,
/// and an offer to move what was left over into Savings.
struct MonthlyRecap: View {
    @Query(sort: \Budget.createdAt) private var budgets: [Budget]
    @Query(sort: \SavingsGoal.createdAt) private var goals: [SavingsGoal]
    @Environment(\.modelContext) private var context
    @AppStorage(IncomeStore.key) private var income: Double = 0
    @AppStorage("recapDismissed") private var dismissedMonth: Double = 0

    private var lastMonth: Date {
        Calendar.current.date(byAdding: .month, value: -1, to: ViewMonth.currentStart) ?? ViewMonth.currentStart
    }
    private var summary: MonthSummary { MonthSummary(budgets: budgets, income: income, month: lastMonth) }
    private var savings: Budget? { budgets.first { $0.category.isSavings } }

    static func isDue(now: Date = .now) -> Bool {
        #if DEBUG
        if ProcessInfo.processInfo.environment["STACKS_RECAP"] == "1" { return true }
        #endif
        return Calendar.current.component(.day, from: now) <= 7
    }

    var body: some View {
        if Self.isDue(), summary.hasActivity, dismissedMonth != lastMonth.timeIntervalSince1970 {
            card
        }
    }

    private var card: some View {
        let s = summary
        let monthName = lastMonth.formatted(.dateTime.month(.wide))
        let streak = MonthSummary.streak(budgets: budgets, income: income, before: ViewMonth.currentStart)
        let biggest = budgets.filter { !$0.category.isSavings }.max { $0.spent(in: lastMonth) < $1.spent(in: lastMonth) }
        let leftover = s.remaining
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("\(monthName) recap").font(Look.font(13)).foregroundStyle(Look.ink)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 12, weight: .black)).foregroundStyle(Look.dim).padding(6)
                }
                .accessibilityLabel("Dismiss recap")
            }
            Text(s.isOver ? "Over plan by \(abs(leftover).money)" : "Under plan by \(leftover.money)")
                .font(Look.font(18))
                .foregroundStyle(s.isOver ? Look.bad : Look.good)
                .minimumScaleFactor(0.6).lineLimit(1)
            if let biggest, biggest.spent(in: lastMonth) > 0 {
                line("Biggest", "\(biggest.name) · \(biggest.spent(in: lastMonth).money)")
            }
            if s.saved > 0 { line("Saved", s.saved.money) }
            if streak > 0 {
                line("Streak", streak == 1 ? "1 month on plan" : "\(streak) months on plan")
            }
            if !s.isOver, leftover >= 1 {
                Text("Give your leftover a job: stash it and earn XP.")
                    .font(Look.font(12, weight: .medium)).foregroundStyle(Look.dim).padding(.top, 4).sentence()
                Button("Stash \(leftover.money) in \(savings?.name ?? "Savings")") { moveLeftover(leftover) }
                    .buttonStyle(PrimaryButtonStyle())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(border: s.isOver ? Look.bad : Look.good)
    }

    private func line(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(Look.font(10)).foregroundStyle(Look.dim)
            Spacer()
            Text(value).font(Look.font(11)).foregroundStyle(Look.ink).lineLimit(1).minimumScaleFactor(0.7)
        }
    }

    /// Logged on the last day of last month, so it counts toward that month's savings.
    private func moveLeftover(_ amount: Double) {
        let cal = Calendar.current
        let lastDay = cal.date(byAdding: DateComponents(day: -1, hour: 12), to: ViewMonth.currentStart) ?? lastMonth
        let note = "Leftover from " + lastMonth.formatted(.dateTime.month(.wide))
        SaveRecorder.record(amount.rounded(toPlaces: 2), goal: nil, note: note, date: lastDay,
                            budgets: budgets, goals: goals, income: income, in: context)
        dismiss()
    }

    private func dismiss() {
        withAnimation { dismissedMonth = lastMonth.timeIntervalSince1970 }
    }
}

private extension Double {
    func rounded(toPlaces places: Int) -> Double {
        let m = pow(10, Double(places))
        return (self * m).rounded() / m
    }
}
