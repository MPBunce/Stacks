import SwiftData
import SwiftUI

/// Logs spending or a save, or edits one when `editing` is set.
struct AddEntryView: View {
    var editing: Expense? = nil
    var startSaving = false
    var goal: SavingsGoal? = nil

    @Query(sort: \Budget.createdAt) private var budgets: [Budget]
    @Query(sort: \Expense.date, order: .reverse) private var history: [Expense]
    @Query(sort: \SavingsGoal.createdAt) private var goals: [SavingsGoal]
    @Query(sort: \Subcategory.createdAt) private var allSubs: [Subcategory]
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.viewMonth) private var viewMonth
    @AppStorage(IncomeStore.key) private var income: Double = 0

    @State private var saving = false
    @State private var amountText = ""
    @State private var title = ""
    @State private var noteText = ""
    @State private var date = Date()
    @State private var selected: Budget?
    @State private var subSelected: Subcategory?
    @State private var goalSelected: SavingsGoal?
    @State private var repeatFreq: RepeatFrequency?
    /// Set once the user picks a budget themselves, so typing a name no longer changes it.
    @State private var pickedBudget = false
    @State private var showNewGoal = false
    @FocusState private var amountFocused: Bool

    private var amount: Double? { amountText.moneyValue }
    private var spendBudgets: [Budget] { budgets.filter { !$0.category.isSavings } }
    private var subsForSelected: [Subcategory] { allSubs.filter { $0.budget == selected } }
    private var canSave: Bool { (amount ?? 0) > 0 && (saving || selected != nil) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                TitleText(text: editing != nil ? "Edit" : (saving ? "Save money" : "Log spending"), size: 26)
                if editing == nil { modeSwitch }
                amountField
                if saving { saveFields } else { spendFields }
                if let editing {
                    Button("Delete") {
                        editing.deleteWithUndo(in: context)
                        dismiss()
                    }
                    .font(Look.font(14)).foregroundStyle(Look.bad)
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
        // Pinned under the content, so it rides up above the keyboard instead of hiding behind it.
        .safeAreaInset(edge: .bottom) {
            Button(saving ? Look.style.saveVerb : "Save") { save() }
                .buttonStyle(PrimaryButtonStyle(fill: saving ? Look.good : Look.accent,
                                                textColor: saving ? Look.good.readableText : Look.onAccent))
                .disabled(!canSave)
                .padding(.horizontal, 16).padding(.vertical, 10)
                .background(Look.bg.opacity(Look.style == .pixel ? 0.95 : 1))
        }
        .onAppear(perform: load)
        .sheet(isPresented: $showNewGoal) {
            GoalEditor().presentationBackground { StyleBackground() }.styled()
        }
        .onChange(of: goals.count) { old, new in
            // A goal made from here gets picked straight away.
            if new > old { goalSelected = goals.max { $0.createdAt < $1.createdAt } }
        }
    }

    // MARK: - Shared parts

    private var modeSwitch: some View {
        HStack(spacing: 4) {
            modeButton("Spend", on: !saving) { saving = false }
            modeButton("Save", on: saving) { saving = true }
        }
        .padding(3)
        .background(Look.panelDim, in: RoundedRectangle(cornerRadius: Look.style.radius, style: .continuous))
    }

    private func modeButton(_ label: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button { withAnimation(.snappy) { action() } } label: {
            Text(label)
                .font(Look.font(14))
                .foregroundStyle(on ? Look.onAccent : Look.ink)
                .frame(maxWidth: .infinity).padding(.vertical, 9)
                .background(on ? Look.accent : .clear, in: RoundedRectangle(cornerRadius: max(Look.style.radius - 3, 0), style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var amountField: some View {
        TextField("", text: $amountText, prompt: Text("0").foregroundStyle(Look.dim.opacity(0.5)))
            .font(Look.font(48))
            .foregroundStyle(saving ? Look.good : Look.ink)
            .multilineTextAlignment(.center)
            .keyboardType(.decimalPad)
            .focused($amountFocused)
            .padding(.vertical, 6)
            .onChange(of: amountText) { _, new in
                let clean = QuickAdd.numbersOnly(new)
                if clean != new { amountText = clean }
            }
            .accessibilityLabel("Amount")
    }

    private var dateRow: some View {
        HStack {
            SectionLabel(text: "Date")
            Spacer()
            DatePicker("Date", selection: $date, in: ...Date(), displayedComponents: .date).labelsHidden()
        }
    }

    // MARK: - Save mode

    private var saveFields: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionLabel(text: "Toward")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    Chip(label: "Just saving", on: goalSelected == nil, color: Look.good) { goalSelected = nil }
                    ForEach(goals.filter { !$0.isDone || $0 == goalSelected }) { g in
                        Chip(label: g.name, icon: g.symbol, on: goalSelected == g, color: Look.good) { goalSelected = g }
                    }
                    Chip(label: "New goal", icon: "plus", on: false) { showNewGoal = true }
                }
                .padding(.trailing, 4)
            }
            if editing == nil { rewardPreview }
            InputField(placeholder: "Note (optional)", text: $noteText)
            dateRow
        }
    }

    /// What this save will earn, before you commit.
    private var rewardPreview: some View {
        let game = GameState.make(budgets: budgets, goals: goals, income: income)
        let xp = game.xpFor(save: amount ?? 0)
        return HStack(spacing: 10) {
            Image(systemName: "sparkles").foregroundStyle(Look.accentOnBg)
            VStack(alignment: .leading, spacing: 2) {
                Text("+\(xp) XP").font(Look.font(15)).foregroundStyle(Look.ink)
                Text(game.savedThisWeek ? "Streak already safe this week"
                     : (game.streak > 0 ? "Keeps your \(game.streak)-week streak alive" : "Starts a save streak"))
                    .font(Look.font(12, weight: .medium)).foregroundStyle(Look.dim)
            }
            Spacer()
            if let g = goalSelected, let a = amount, a > 0 {
                Text("\(Int((min((g.saved + a) / g.target, 1) * 100).rounded()))%")
                    .font(Look.font(15)).foregroundStyle(Look.good)
            }
        }
        .card()
    }

    // MARK: - Spend mode

    private var spendFields: some View {
        VStack(alignment: .leading, spacing: 14) {
            if spendBudgets.isEmpty {
                Text("Create a budget first, then log spending here.")
                    .font(Look.font(13, weight: .medium)).foregroundStyle(Look.dim)
            }
            if editing == nil, !frequent.isEmpty {
                SectionLabel(text: "Quick add")
                chipRow { ForEach(frequent, id: \.persistentModelID) { quickChip($0) } }
            }
            SectionLabel(text: "Budget")
            chipRow {
                ForEach(spendBudgets) { b in
                    Chip(label: b.name, icon: b.category.icon, on: selected == b, color: b.category.color) {
                        selected = b; subSelected = nil; pickedBudget = true
                    }
                }
            }
            if selected != nil, !subsForSelected.isEmpty {
                SectionLabel(text: "Category")
                chipRow {
                    Chip(label: "None", on: subSelected == nil) { subSelected = nil }
                    ForEach(subsForSelected) { sub in Chip(label: sub.name, on: subSelected == sub) { subSelected = sub } }
                }
            }
            InputField(placeholder: "Name: rent, groceries, coffee...", text: $title)
                .onChange(of: title) { _, new in rememberBudget(for: new) }
            InputField(placeholder: "Note (optional)", text: $noteText)
            dateRow
            if editing == nil {
                SectionLabel(text: "Repeats")
                chipRow {
                    Chip(label: "One time", on: repeatFreq == nil) { repeatFreq = nil }
                    ForEach(RepeatFrequency.allCases) { f in Chip(label: f.title, on: repeatFreq == f) { repeatFreq = f } }
                }
                if let repeatFreq {
                    Text("Logged on the date above, then \(repeatFreq.title.lowercased()). Manage it in Budgets.")
                        .font(Look.font(12, weight: .medium)).foregroundStyle(Look.dim)
                }
            }
        }
    }

    private func chipRow<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) { content() }.padding(.trailing, 4)
        }
    }

    private var frequent: [Expense] { QuickAdd.frequent(history.filter { $0.budget?.category.isSavings == false }) }

    /// Typing a name you've used before picks the budget you used for it.
    private func rememberBudget(for name: String) {
        guard !pickedBudget, let match = QuickAdd.lastUse(of: name, in: history),
              let budget = match.budget, !budget.category.isSavings else { return }
        selected = budget
        subSelected = match.subcategory
    }

    private func quickChip(_ e: Expense) -> some View {
        Chip(label: "\(e.title) · \(e.amount.shortMoney)", on: false) {
            amountText = QuickAdd.text(for: e.amount)
            title = e.title
            selected = e.budget
            subSelected = e.subcategory
            pickedBudget = true
        }
    }

    // MARK: - Loading and saving

    private func load() {
        if let editing {
            saving = editing.budget?.category.isSavings ?? false
            selected = editing.budget
            subSelected = editing.subcategory
            goalSelected = editing.goal
            amountText = QuickAdd.text(for: editing.amount)
            title = editing.title
            noteText = editing.note
            date = editing.date
            pickedBudget = true
        } else {
            saving = startSaving
            goalSelected = goal
            if selected == nil { selected = spendBudgets.first }
            date = ViewMonth.defaultDate(in: viewMonth)
            amountFocused = true
        }
    }

    private func save() {
        guard let amount, amount > 0 else { return }
        let note = noteText.trimmingCharacters(in: .whitespaces)
        if saving {
            saveMoney(amount, note: note)
        } else if let selected {
            let name = title.trimmingCharacters(in: .whitespaces)
            if let editing {
                (editing.amount, editing.title, editing.note, editing.date) = (amount, name, note, date)
                (editing.budget, editing.subcategory, editing.goal) = (selected, subSelected, nil)
            } else if let repeatFreq {
                context.insert(RecurringExpense(title: name, amount: amount, frequency: repeatFreq, startDate: date, budget: selected, subcategory: subSelected, note: note))
                RecurringEngine.process(in: context)
            } else {
                context.insert(Expense(title: name, amount: amount, date: date, budget: selected, subcategory: subSelected, note: note))
            }
        }
        try? context.save()
        dismiss()
    }

    /// Puts money in savings and hands out whatever it earned.
    private func saveMoney(_ amount: Double, note: String) {
        let savings = GameState.savingsBudget(in: context, budgets: budgets)
        let name = goalSelected?.name ?? "Savings"
        if let editing {
            (editing.amount, editing.title, editing.note, editing.date) = (amount, name, note, date)
            (editing.budget, editing.subcategory, editing.goal) = (savings, nil, goalSelected)
            return
        }
        let months = GameState.monthsOnPlan(budgets: budgets, income: income)
        let saves = GameState.saves(in: budgets)
        let doneBefore = goals.filter(\.isDone).count
        let finishes = goalSelected.map { !$0.isDone && $0.saved + amount >= $0.target } ?? false
        let before = SaveGame(saves: saves, monthsOnPlan: months, goalsSet: goals.count, goalsDone: doneBefore,
                              currency: Currency.code)
        let after = SaveGame(saves: saves + [SaveEvent(date: date, amount: amount)], monthsOnPlan: months,
                             goalsSet: goals.count, goalsDone: doneBefore + (finishes ? 1 : 0), currency: Currency.code)
        context.insert(Expense(title: name, amount: amount, date: date, budget: savings, note: note, goal: goalSelected))
        RewardCenter.shared.award(before: before, after: after, goalDone: finishes ? goalSelected?.name : nil)
    }
}
