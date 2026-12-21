import SwiftData
import SwiftUI

/// "Should I buy it?": type a price, see what it costs your plan and goals, then buy it or skip it and save it.
struct ImpulseCheckView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Budget.createdAt) private var budgets: [Budget]
    @Query(sort: \SavingsGoal.createdAt) private var goals: [SavingsGoal]
    @AppStorage(IncomeStore.key) private var income: Double = 0
    @State private var priceText = DemoData.impulsePrice ?? ""
    @State private var what = ""
    @FocusState private var focused: Bool

    private var price: Double { max(priceText.moneyValue ?? 0, 0) }
    private var summary: MonthSummary { MonthSummary(budgets: budgets, income: income, month: .now) }
    private var daysLeft: Int {
        let cal = Calendar.current
        let days = cal.range(of: .day, in: .month, for: .now)?.count ?? 30
        return max(days - cal.component(.day, from: .now) + 1, 1)
    }
    private var perDay: Double { max(summary.remaining, 0) / Double(daysLeft) }
    private var fun: Budget? { budgets.first { $0.category == .fun } }
    /// The goal a skipped buy goes toward: the savings goal closest to done.
    private var goal: SavingsGoal? {
        goals.filter { !$0.isDebt && !$0.isDone }.max { $0.progress < $1.progress }
    }
    /// Average saved per week over the last 8 weeks.
    private var weeklyPace: Double {
        let since = Calendar.current.date(byAdding: .day, value: -56, to: .now) ?? .now
        return GameState.saves(in: budgets).filter { $0.date >= since }.reduce(0) { $0 + $1.amount } / 8
    }

    private enum Verdict { case easy, fits, over }
    private var verdict: Verdict {
        if price > summary.remaining { return .over }
        if let fun, price > fun.limit - fun.spent(in: .now) { return .fits }
        return price <= perDay ? .easy : .fits
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                TitleText(text: "Should I buy it?", size: 26)
                TextField("0", text: $priceText)
                    .keyboardType(.decimalPad).focused($focused)
                    .font(Look.font(52)).foregroundStyle(Look.heading)
                    .multilineTextAlignment(.center)
                    .accessibilityLabel("Price")
                InputField(placeholder: "What is it? (optional)", text: $what)
                if price > 0 { impact }
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
        .onAppear { focused = priceText.isEmpty }
    }

    @ViewBuilder private var impact: some View {
        let s = Look.style.statusWords
        let (word, color, advice): (String, Color, String) = switch verdict {
        case .easy: (s.good, Look.good, "Fits inside today's budget.")
        case .fits: (s.close, Look.warn, "You can afford it, but it eats into the rest of the month.")
        case .over: (s.over, Look.bad, "This would put you over your plan for the month.")
        }
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                StatusPill(text: word, color: color)
                Spacer()
            }
            Text(advice).font(Look.font(14)).foregroundStyle(Look.ink)
            line("Left this month", "\(summary.remaining.money) → \((summary.remaining - price).money)")
            if perDay > 0 { line("Days of spending", days(price / perDay)) }
            if let fun { line("Fun money left", (fun.limit - fun.spent(in: .now) - price).money) }
            if let goal {
                if weeklyPace > 0 {
                    line("Delays \(goal.name)", "≈ " + days(price / (weeklyPace / 7)))
                } else {
                    line("Of \(goal.name)", "\(Int((price / max(goal.target, 1) * 100).rounded()))%")
                }
            }
        }
        .card(border: color)
        .accessibilityElement(children: .combine)

        Button("Skip it and save \(price.money)") { skip() }
            .buttonStyle(PrimaryButtonStyle(fill: Look.good, textColor: Look.good.readableText))
        Text("Skipping logs a save\(goal.map { " toward \($0.name)" } ?? ""), earns XP and counts toward the Willpower badge.")
            .font(Look.font(11, weight: .medium)).foregroundStyle(Look.dim)
        Button("I'll think about it") { dismiss() }
            .font(Look.font(13)).foregroundStyle(Look.accentOnBg).frame(maxWidth: .infinity)
    }

    private func days(_ d: Double) -> String {
        d < 1 ? "under a day" : "\(Int(d.rounded())) day\(Int(d.rounded()) == 1 ? "" : "s")"
    }

    private func line(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(Look.font(13, weight: .medium)).foregroundStyle(Look.dim)
            Spacer()
            Text(value).font(Look.font(14)).foregroundStyle(Look.ink)
        }
    }

    private func skip() {
        let name = what.trimmingCharacters(in: .whitespaces)
        SaveRecorder.record(price, goal: goal, note: GameState.skipNote + " " + (name.isEmpty ? "a buy" : name),
                            budgets: budgets, goals: goals, income: income, in: context)
        dismiss()
    }
}
