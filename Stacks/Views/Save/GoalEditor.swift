import SwiftData
import SwiftUI

/// Make a new goal or debt, or edit one.
struct GoalEditor: View {
    var editing: SavingsGoal? = nil
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var targetText = ""
    @State private var symbol = "star"
    @State private var hasDeadline = false
    @State private var deadline = Calendar.current.date(byAdding: .month, value: 6, to: .now) ?? .now
    @State var isDebt = false
    @State private var aprText = ""

    private var target: Double? { targetText.moneyValue.flatMap { $0 > 0 ? $0 : nil } }
    private var apr: Double { isDebt ? max(aprText.moneyValue ?? 0, 0) : 0 }
    private var trimmed: String { name.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                TitleText(text: editing == nil ? (isDebt ? "New debt" : "New goal") : "Edit", size: 26)
                if editing == nil {
                    Picker("Kind", selection: $isDebt) {
                        Text("Save up").tag(false)
                        Text("Pay off a debt").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: isDebt) { _, debt in symbol = debt ? "creditcard" : "star" }
                }
                SectionLabel(text: isDebt ? "Which debt" : "What for")
                InputField(placeholder: isDebt ? "Credit card, car loan, student loan..." : "Japan trip, new car, rainy day...", text: $name)
                SectionLabel(text: isDebt ? "Balance owed" : "Target")
                InputField(placeholder: "2000", text: $targetText, keyboard: .decimalPad)
                if isDebt {
                    SectionLabel(text: "Interest rate (APR %, optional)")
                    InputField(placeholder: "19.9", text: $aprText, keyboard: .decimalPad)
                    Text("Payments you log here count as saves, so paying down debt earns XP too.")
                        .font(Look.font(12, weight: .medium)).foregroundStyle(Look.dim).sentence()
                }
                SectionLabel(text: "Icon")
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 10) {
                    ForEach(isDebt ? SavingsGoal.debtSymbols : SavingsGoal.symbols, id: \.self) { s in
                        Button { symbol = s } label: {
                            Image(systemName: s)
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(symbol == s ? Look.onAccent : Look.ink)
                                .frame(width: 44, height: 44)
                                .background(symbol == s ? Look.accent : Look.panelDim,
                                            in: RoundedRectangle(cornerRadius: min(Look.style.radius, 12)))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(s)
                    }
                }
                Toggle(isOn: $hasDeadline) {
                    Text(isDebt ? "Pay off by a date" : "Finish by a date").font(Look.font(14)).foregroundStyle(Look.ink)
                }
                .tint(Look.good)
                if hasDeadline {
                    DatePicker("Date", selection: $deadline, in: Date()..., displayedComponents: .date)
                        .labelsHidden()
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                Button(editing == nil ? (isDebt ? "Add debt" : "Create goal") : "Save") { save() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(trimmed.isEmpty || target == nil)
                    .padding(.top, 6)
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
        .onAppear {
            guard let editing else { return }
            name = editing.name
            targetText = QuickAdd.text(for: editing.target)
            symbol = editing.symbol
            isDebt = editing.isDebt
            aprText = editing.apr > 0 ? QuickAdd.text(for: editing.apr) : ""
            hasDeadline = editing.deadline != nil
            if let d = editing.deadline { deadline = d }
        }
    }

    private func save() {
        guard let target, !trimmed.isEmpty else { return }
        if let editing {
            editing.name = trimmed
            editing.target = target
            editing.symbol = symbol
            editing.deadline = hasDeadline ? deadline : nil
            editing.apr = apr
        } else {
            let goal = SavingsGoal(name: trimmed, target: target, symbol: symbol, deadline: hasDeadline ? deadline : nil)
            goal.isDebt = isDebt
            goal.apr = apr
            context.insert(goal)
        }
        try? context.save()
        dismiss()
    }
}
