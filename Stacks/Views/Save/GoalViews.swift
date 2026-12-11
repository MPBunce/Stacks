import SwiftData
import SwiftUI

struct GoalRow: View {
    let goal: SavingsGoal

    var body: some View {
        content.accessibilityElement(children: .combine)
    }

    @ViewBuilder private var content: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: goal.isDone ? "checkmark.seal.fill" : goal.symbol)
                    .foregroundStyle(goal.isDone ? Look.good : Look.accentOnBg)
                    .iconSlot(24)
                Text(goal.name).font(Look.font(15)).foregroundStyle(Look.ink).lineLimit(1)
                Spacer()
                Text("\(Int((min(goal.progress, 1) * 100).rounded()))%").font(Look.font(14)).foregroundStyle(Look.good)
            }
            ProgressBar(progress: min(goal.progress, 1), neutral: true)
            Text("\(goal.saved.money) of \(goal.target.money)")
                .font(Look.font(11, weight: .medium)).foregroundStyle(Look.dim)
        }
        .card()
    }
}

struct GoalDetailView: View {
    let goal: SavingsGoal
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var showAdd = false
    @State private var showEdit = false
    @State private var confirmDelete = false

    private var history: [Expense] { goal.saves.sorted { $0.date > $1.date } }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                HStack {
                    BackButton()
                    Spacer()
                    Button("Edit") { showEdit = true }.font(Look.font(13)).foregroundStyle(Look.accentOnBg)
                }
                VStack(spacing: 10) {
                    Image(systemName: goal.symbol).font(.system(size: 30, weight: .semibold)).foregroundStyle(Look.accentOnBg)
                    Text(goal.name).font(Look.font(22)).foregroundStyle(Look.heading).multilineTextAlignment(.center)
                    Text(goal.saved.money).font(Look.font(38)).foregroundStyle(Look.ink).minimumScaleFactor(0.5).lineLimit(1)
                    Text("of \(goal.target.money) · \(Int((min(goal.progress, 1) * 100).rounded()))%")
                        .font(Look.font(13, weight: .medium)).foregroundStyle(Look.dim)
                    ProgressBar(progress: min(goal.progress, 1), neutral: true, height: 14)
                }
                .card()
                plan
                Button(goal.isDone ? "Goal reached" : "Add to goal") { showAdd = true }
                    .buttonStyle(PrimaryButtonStyle())
                VStack(alignment: .leading, spacing: 10) {
                    SectionLabel(text: "Saves")
                    if history.isEmpty {
                        Text("Nothing yet. Your first save gets this started.")
                            .font(Look.font(12, weight: .medium)).foregroundStyle(Look.dim)
                    }
                    ForEach(history) { e in
                        HStack {
                            Text(e.date.formatted(date: .abbreviated, time: .omitted)).font(Look.font(13, weight: .medium)).foregroundStyle(Look.ink)
                            Spacer()
                            Text("+" + e.amount.money).font(Look.font(13)).foregroundStyle(Look.good)
                        }
                    }
                }
                .card()
                Button("Delete goal") { confirmDelete = true }
                    .font(Look.font(13)).foregroundStyle(Look.bad)
                    .padding(.top, 8)
            }
            .padding(16)
        }
        .background(StyleBackground())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showAdd) {
            AddEntryView(startSaving: true, goal: goal).presentationBackground { StyleBackground() }.styled()
        }
        .sheet(isPresented: $showEdit) {
            GoalEditor(editing: goal).presentationBackground { StyleBackground() }.styled()
        }
        .confirmationDialog("Delete this goal? Its saves stay in your savings.", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                context.delete(goal)
                try? context.save()
                dismiss()
            }
        }
    }

    @ViewBuilder private var plan: some View {
        if !goal.isDone {
            VStack(spacing: 8) {
                if let weekly = goal.weeklyNeeded(), let deadline = goal.deadline {
                    line("Save each week", weekly.money)
                    line("To finish by", deadline.formatted(.dateTime.month(.abbreviated).day().year()))
                }
                if let finish = goal.projectedFinish() {
                    line("At your pace", finish.formatted(.dateTime.month(.wide).year()))
                }
                line("Still to go", goal.remaining.money)
            }
            .card()
        }
    }

    private func line(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(Look.font(13, weight: .medium)).foregroundStyle(Look.dim)
            Spacer()
            Text(value).font(Look.font(14)).foregroundStyle(Look.ink)
        }
    }
}

/// Make a new goal, or edit one.
struct GoalEditor: View {
    var editing: SavingsGoal? = nil
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var targetText = ""
    @State private var symbol = "star"
    @State private var hasDeadline = false
    @State private var deadline = Calendar.current.date(byAdding: .month, value: 6, to: .now) ?? .now

    private var target: Double? { targetText.moneyValue.flatMap { $0 > 0 ? $0 : nil } }
    private var trimmed: String { name.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                TitleText(text: editing == nil ? "New goal" : "Edit goal", size: 26)
                SectionLabel(text: "What for")
                InputField(placeholder: "Japan trip, new car, rainy day...", text: $name)
                SectionLabel(text: "Target")
                InputField(placeholder: "2000", text: $targetText, keyboard: .decimalPad)
                SectionLabel(text: "Icon")
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 10) {
                    ForEach(SavingsGoal.symbols, id: \.self) { s in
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
                    Text("Finish by a date").font(Look.font(14)).foregroundStyle(Look.ink)
                }
                .tint(Look.good)
                if hasDeadline {
                    DatePicker("Date", selection: $deadline, in: Date()..., displayedComponents: .date)
                        .labelsHidden()
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                Button(editing == nil ? "Create goal" : "Save") { save() }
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
        } else {
            context.insert(SavingsGoal(name: trimmed, target: target, symbol: symbol, deadline: hasDeadline ? deadline : nil))
        }
        try? context.save()
        dismiss()
    }
}
