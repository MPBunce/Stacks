import SwiftUI

/// Debts to pay down on the Save tab, in payoff order, with the one to focus on marked.
struct DebtsSection: View {
    let debts: [SavingsGoal]
    @Binding var order: PayoffOrder
    let onNew: () -> Void

    var body: some View {
        let open = order.sorted(debts)
        let paid = debts.filter(\.isDone)
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionLabel(text: "Debts")
                Spacer()
                Button(action: onNew) {
                    Label("Add debt", systemImage: "plus").font(Look.font(12)).foregroundStyle(Look.accentOnBg)
                }
            }
            if debts.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Paying something off?").font(Look.font(15)).foregroundStyle(Look.ink)
                    Text("Add a card or loan. Payments earn XP like saves, and paying one off earns \(SaveGame.xpPerGoal) XP.")
                        .font(Look.font(12, weight: .medium)).foregroundStyle(Look.dim).sentence()
                }
                .card()
                .onTapGesture(perform: onNew)
            } else {
                if open.count > 1 { orderPicker }
                ForEach(Array(open.enumerated()), id: \.element.persistentModelID) { i, debt in
                    NavigationLink(value: debt) {
                        GoalRow(goal: debt)
                            .overlay(alignment: .topTrailing) {
                                if i == 0 { StatusPill(text: "Focus", color: Look.warn).padding(8).offset(y: -18) }
                            }
                    }
                    .buttonStyle(.plain)
                }
                ForEach(paid) { debt in
                    NavigationLink(value: debt) { GoalRow(goal: debt) }.buttonStyle(.plain)
                }
            }
        }
    }

    private var orderPicker: some View {
        VStack(alignment: .leading, spacing: 6) {
            Picker("Payoff order", selection: $order) {
                ForEach(PayoffOrder.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            Text(order.blurb + " Put extra money toward the one marked Focus.")
                .font(Look.font(11, weight: .medium)).foregroundStyle(Look.dim)
        }
    }
}
