import SwiftUI

/// The big number: what's left to spend this month, with pace and a single bar.
/// Pixel keeps its mascot on a coin tower; other styles keep it clean.
struct HeroCard: View {
    let summary: MonthSummary
    @Environment(\.viewMonth) private var month
    @State private var dropTrigger = 0
    @State private var squash = false

    private var isCurrent: Bool { ViewMonth.isCurrent(month) }
    private var mood: MascotMood { summary.isOver ? .crumbled : (summary.fraction > 0.8 ? .worried : .happy) }
    private var coins: Int { summary.fraction >= 1 ? 0 : max(1, Int(ceil((1 - summary.fraction) * 7))) }

    private var status: (text: String, color: Color) {
        let w = Look.style.statusWords
        switch mood {
        case .crumbled: return (w.over, Look.bad)
        case .worried: return (w.close, Look.warn)
        case .happy: return (w.good, Look.good)
        }
    }

    private var daysLeft: Int {
        let cal = Calendar.current
        let total = cal.range(of: .day, in: .month, for: .now)?.count ?? 30
        return max(total - cal.component(.day, from: .now) + 1, 1)
    }

    var body: some View {
        content.accessibilityElement(children: .combine)
    }

    @ViewBuilder private var content: some View {
        VStack(alignment: Look.style.hasMascot ? .center : .leading, spacing: 12) {
            HStack {
                Text(isCurrent ? "Left to spend" : "Left in " + month.formatted(.dateTime.month(.wide)))
                    .font(Look.font(13, weight: .medium)).foregroundStyle(Look.dim)
                Spacer()
                StatusPill(text: status.text, color: status.color)
            }
            if Look.style.hasMascot { tower }
            Text((summary.isOver ? "−" : "") + abs(summary.remaining).money)
                .font(Look.font(Look.style.hasMascot ? 44 : 46))
                .foregroundStyle(summary.isOver ? Look.bad : Look.heading)
                .minimumScaleFactor(0.5).lineLimit(1)
            if let line = detailLine {
                Text(line).font(Look.font(13, weight: .medium)).foregroundStyle(paceColor)
            }
            ProgressBar(progress: summary.fraction)
            Text("Spent \(summary.spending.money) of \(summary.spendable.money)")
                .font(Look.font(11, weight: .medium)).foregroundStyle(Look.dim).sentence()
        }
        .card(border: Look.style.hasMascot ? status.color : nil)
        .onChange(of: summary.spending) { old, new in
            guard new > old, Look.style.hasMascot else { return }
            dropTrigger += 1
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                withAnimation(.spring(response: 0.18, dampingFraction: 0.35)) { squash = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) { squash = false }
                }
            }
        }
    }

    private var pace: Double { summary.pace() }
    private var paceColor: Color { summary.isOver ? Look.bad : (pace >= 0 ? Look.dim : Look.warn) }

    private var detailLine: String? {
        if summary.isOver { return "Over your plan for the month" }
        guard isCurrent, summary.spendable > 0 else { return nil }
        let perDay = (max(summary.remaining, 0) / Double(daysLeft)).money + " a day"
        if abs(pace) < 1 { return perDay + " · right on pace" }
        return perDay + " · " + (pace > 0 ? "\(pace.money) ahead of pace" : "\(abs(pace).money) over pace")
    }

    private var tower: some View {
        VStack(spacing: 10) {
            SpeechBubble(text: Mascot.current.message(mood))
            CoinTower(coins: coins, overBudget: summary.isOver, worried: mood == .worried)
                .scaleEffect(x: squash ? 1.06 : 1, y: squash ? 0.93 : 1, anchor: .bottom)
                .frame(height: 230, alignment: .bottom)
                .overlay(alignment: .bottom) { CoinDrop(trigger: dropTrigger).padding(.bottom, 110) }
        }
    }
}

/// A budget in one compact line plus a thin bar.
struct BudgetMiniRow: View {
    let budget: Budget
    @Environment(\.viewMonth) private var month

    var body: some View {
        content.accessibilityElement(children: .combine)
    }

    @ViewBuilder private var content: some View {
        let spent = budget.spent(in: month)
        let f = budget.fractionSpent(in: month)
        let saves = budget.category.isSavings
        VStack(spacing: 7) {
            HStack {
                Image(systemName: budget.category.icon).foregroundStyle(budget.category.color).iconSlot(22)
                Text(budget.name).font(Look.font(14)).foregroundStyle(Look.ink).lineLimit(1)
                Spacer()
                Text(label(spent: spent, f: f, saves: saves))
                    .font(Look.font(13)).foregroundStyle(color(f: f, saves: saves))
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            ProgressBar(progress: saves ? min(f, 1) : f, neutral: saves, height: 6)
        }
        .contentShape(Rectangle())
    }

    private func label(spent: Double, f: Double, saves: Bool) -> String {
        let limit = budget.limit(in: month)
        if saves {
            if limit <= 0 { return "\(spent.money) saved" }
            return spent >= limit ? "Goal met" : "\((limit - spent).money) to go"
        }
        return f > 1 ? "\((spent - limit).money) over" : "\((limit - spent).money) left"
    }

    private func color(f: Double, saves: Bool) -> Color {
        saves ? Look.good : (f > 1 ? Look.bad : (f > 0.8 ? Look.warn : Look.dim))
    }
}

/// A coin that drops onto the Pixel tower whenever spending is logged.
private struct CoinDrop: View {
    let trigger: Int
    @State private var fall = false
    @State private var visible = false

    var body: some View {
        PixelSprite(rows: Sprites.coin, palette: Sprites.gold)
            .frame(width: 44)
            .offset(y: fall ? 0 : -220)
            .opacity(visible ? 1 : 0)
            .allowsHitTesting(false)
            .onChange(of: trigger) { _, _ in
                fall = false
                visible = true
                withAnimation(.easeIn(duration: 0.5)) { fall = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) { visible = false }
            }
    }
}
