import SwiftData
import SwiftUI

/// In the first week of a month: how last month went, the streak of months on plan,
/// and an offer to move what was left over into Savings.
struct MonthlyRecap: View {
    @Query(sort: \Budget.createdAt) private var budgets: [Budget]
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
        let monthName = lastMonth.formatted(.dateTime.month(.wide)).uppercased()
        let streak = MonthSummary.streak(budgets: budgets, income: income, before: ViewMonth.currentStart)
        let biggest = budgets.filter { !$0.category.isSavings }.max { $0.spent(in: lastMonth) < $1.spent(in: lastMonth) }
        let leftover = s.remaining
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("\(monthName) RECAP").font(Pixel.font(13)).foregroundStyle(Pixel.ink)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 12, weight: .black)).foregroundStyle(Pixel.dim).padding(6)
                }
                .accessibilityLabel("Dismiss recap")
            }
            Text(s.isOver ? "OVER PLAN BY \(abs(leftover).money)" : "UNDER PLAN BY \(leftover.money)")
                .font(Pixel.font(18))
                .foregroundStyle(s.isOver ? Pixel.red : Pixel.green)
                .minimumScaleFactor(0.6).lineLimit(1)
            if let biggest, biggest.spent(in: lastMonth) > 0 {
                line("BIGGEST", "\(biggest.name.uppercased()) · \(biggest.spent(in: lastMonth).money)")
            }
            if s.saved > 0 { line("SAVED", s.saved.money) }
            if streak > 0 {
                line("STREAK", streak == 1 ? "1 MONTH ON PLAN" : "\(streak) MONTHS ON PLAN")
            }
            if !s.isOver, leftover >= 1, let savings {
                Button("MOVE \(leftover.money) TO \(savings.name.uppercased())") {
                    moveLeftover(leftover, to: savings)
                }
                .buttonStyle(PixelButtonStyle())
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pixelPanel(border: s.isOver ? Pixel.red : Pixel.green)
    }

    private func line(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(Pixel.font(10)).foregroundStyle(Pixel.dim)
            Spacer()
            Text(value).font(Pixel.font(11)).foregroundStyle(Pixel.ink).lineLimit(1).minimumScaleFactor(0.7)
        }
    }

    /// Logged on the last day of last month, so it counts toward that month's savings.
    private func moveLeftover(_ amount: Double, to savings: Budget) {
        let cal = Calendar.current
        let lastDay = cal.date(byAdding: DateComponents(day: -1, hour: 12), to: ViewMonth.currentStart) ?? lastMonth
        let name = "Leftover from " + lastMonth.formatted(.dateTime.month(.wide))
        context.insert(Expense(title: name, amount: amount.rounded(toPlaces: 2), date: lastDay, budget: savings))
        try? context.save()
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
