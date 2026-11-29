import SwiftData
import SwiftUI

/// Logs a new expense, or edits one when `editing` is set.
struct AddExpenseView: View {
    var editing: Expense? = nil

    @Query(sort: \Budget.createdAt) private var budgets: [Budget]
    @Query(sort: \Expense.date, order: .reverse) private var history: [Expense]
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var selected: Budget?
    @State private var amountText = ""
    @State private var title = ""
    @State private var noteText = ""
    @State private var date = Date()
    @Environment(\.viewMonth) private var viewMonth
    @State private var repeatFreq: RepeatFrequency?
    @State private var subSelected: Subcategory?
    /// Set once the user picks a budget themselves, so typing a name no longer changes it.
    @State private var pickedBudget = false
    @FocusState private var amountFocused: Bool
    @Query(sort: \Subcategory.createdAt) private var allSubs: [Subcategory]
    private var subsForSelected: [Subcategory] { allSubs.filter { $0.budget == selected } }

    private var amount: Double? { amountText.moneyValue }
    private var canSave: Bool { (amount ?? 0) > 0 && selected != nil }
    private var isEditing: Bool { editing != nil }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                PixelTitle(text: isEditing ? "EDIT COINS" : "SPEND COINS", size: 26)

                if budgets.isEmpty {
                    Text("Create a budget first, then log spending here.")
                        .font(Pixel.font(13, weight: .semibold))
                        .foregroundStyle(Pixel.heading)
                } else {
                    Text("AMOUNT").font(Pixel.font(13)).foregroundStyle(Pixel.heading)
                    PixelField(placeholder: "0.00", text: $amountText, keyboard: .decimalPad)
                        .focused($amountFocused)
                        .onChange(of: amountText) { _, new in
                            let clean = QuickAdd.numbersOnly(new)
                            if clean != new { amountText = clean }
                        }

                    if !isEditing, !frequent.isEmpty {
                        Text("QUICK ADD").font(Pixel.font(13)).foregroundStyle(Pixel.heading)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(frequent, id: \.persistentModelID) { quickChip($0) }
                            }
                            .padding(.trailing, 4)
                        }
                    }

                    Text("BUDGET").font(Pixel.font(13)).foregroundStyle(Pixel.heading)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(budgets) { budget in
                                Button { selected = budget; subSelected = nil; pickedBudget = true } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: budget.category.icon)
                                        Text(budget.name.uppercased()).font(Pixel.font(11))
                                    }
                                    .foregroundStyle(selected == budget ? Color.white : Pixel.ink)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 8)
                                    .background(selected == budget ? budget.category.color : Pixel.parchment)
                                    .overlay(Rectangle().stroke(Pixel.woodDark, lineWidth: 3))
                                }
                            }
                        }
                        .padding(.trailing, 4)
                    }

                    if selected != nil, !subsForSelected.isEmpty {
                        Text("CATEGORY").font(Pixel.font(13)).foregroundStyle(Pixel.heading)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                chip("NONE", on: subSelected == nil) { subSelected = nil }
                                ForEach(subsForSelected) { sub in
                                    chip(sub.name.uppercased(), on: subSelected == sub) { subSelected = sub }
                                }
                            }
                            .padding(.trailing, 4)
                        }
                    }

                    Text("NAME").font(Pixel.font(13)).foregroundStyle(Pixel.heading)
                    PixelField(placeholder: "Rent, Groceries, Coffee...", text: $title)
                        .onChange(of: title) { _, new in rememberBudget(for: new) }

                    Text("NOTE").font(Pixel.font(13)).foregroundStyle(Pixel.heading)
                    PixelField(placeholder: "Optional details", text: $noteText)

                    Text("DATE").font(Pixel.font(13)).foregroundStyle(Pixel.heading)
                    DatePicker("Date", selection: $date, in: ...Date(), displayedComponents: .date)
                        .labelsHidden()
                        .datePickerStyle(.compact)
                        .tint(Pixel.gold)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if !isEditing {
                        Text("REPEATS").font(Pixel.font(13)).foregroundStyle(Pixel.heading)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                chip("ONE-TIME", on: repeatFreq == nil) { repeatFreq = nil }
                                ForEach(RepeatFrequency.allCases) { freq in
                                    chip(freq.title.uppercased(), on: repeatFreq == freq) { repeatFreq = freq }
                                }
                            }
                            .padding(.trailing, 4)
                        }
                        if let repeatFreq {
                            Text("Logged on the date above, then automatically \(repeatFreq.title.lowercased()). Manage it in BUDGETS.")
                                .font(Pixel.font(12, weight: .semibold))
                                .foregroundStyle(Pixel.heading)
                        }
                    }

                    Button("SAVE") { save() }
                        .buttonStyle(PixelButtonStyle())
                        .disabled(!canSave)
                        .padding(.top, 8)

                    if let editing {
                        Button("DELETE") {
                            editing.deleteWithUndo(in: context)
                            dismiss()
                        }
                        .buttonStyle(PixelButtonStyle(fill: Pixel.red, textColor: .white))
                    }
                }
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
        .onAppear(perform: load)
    }

    // MARK: - Loading and saving

    private func load() {
        if let editing {
            selected = editing.budget
            subSelected = editing.subcategory
            amountText = QuickAdd.text(for: editing.amount)
            title = editing.title
            noteText = editing.note
            date = editing.date
            pickedBudget = true
        } else {
            if selected == nil { selected = budgets.first }
            date = ViewMonth.defaultDate(in: viewMonth)
            amountFocused = true
        }
    }

    private func save() {
        guard let amount, let selected else { return }
        let name = title.trimmingCharacters(in: .whitespaces)
        let note = noteText.trimmingCharacters(in: .whitespaces)
        if let editing {
            editing.amount = amount
            editing.title = name
            editing.note = note
            editing.date = date
            editing.budget = selected
            editing.subcategory = subSelected
        } else if let repeatFreq {
            context.insert(RecurringExpense(title: name, amount: amount, frequency: repeatFreq, startDate: date, budget: selected, subcategory: subSelected, note: note))
            RecurringEngine.process(in: context)
        } else {
            context.insert(Expense(title: name, amount: amount, date: date, budget: selected, subcategory: subSelected, note: note))
        }
        try? context.save()
        dismiss()
    }

    // MARK: - Quick add

    private var frequent: [Expense] { QuickAdd.frequent(history) }

    /// Typing a name you've used before picks the budget you used for it.
    private func rememberBudget(for name: String) {
        guard !pickedBudget, let match = QuickAdd.lastUse(of: name, in: history), let budget = match.budget else { return }
        selected = budget
        subSelected = match.subcategory
    }

    private func quickChip(_ e: Expense) -> some View {
        Button {
            amountText = QuickAdd.text(for: e.amount)
            title = e.title
            selected = e.budget
            subSelected = e.subcategory
            pickedBudget = true
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(e.title.uppercased()).font(Pixel.font(11)).foregroundStyle(Pixel.ink).lineLimit(1)
                Text(e.amount.money).font(Pixel.font(10, weight: .bold)).foregroundStyle(e.budget?.category.color ?? Pixel.dim)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Pixel.parchment)
            .overlay(Rectangle().stroke(Pixel.woodDark, lineWidth: 3))
        }
    }

    private func chip(_ label: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(Pixel.font(11))
                .foregroundStyle(on ? Pixel.parchment : Pixel.ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(on ? Pixel.green : Pixel.parchment)
                .overlay(Rectangle().stroke(Pixel.woodDark, lineWidth: 3))
        }
    }
}

/// Picks the expenses worth one-tap re-logging, and remembers which budget a name goes in.
enum QuickAdd {
    /// Up to four named expenses you log most, from the last 90 days. Each is the latest of its kind
    /// (same name, case-insensitive, and budget), most-used first.
    static func frequent(_ history: [Expense], now: Date = .now, limit: Int = 4) -> [Expense] {
        let cutoff = Calendar.current.date(byAdding: .day, value: -90, to: now) ?? now
        var counts: [String: (count: Int, latest: Expense)] = [:]
        for e in history where e.date >= cutoff && e.budget != nil {
            let name = e.title.trimmingCharacters(in: .whitespaces).lowercased()
            guard !name.isEmpty else { continue }
            let key = name + "|" + (e.budget?.name ?? "")
            if let found = counts[key] {
                counts[key] = (found.count + 1, e.date > found.latest.date ? e : found.latest)
            } else {
                counts[key] = (1, e)
            }
        }
        return counts.values
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.latest.date > $1.latest.date }
            .prefix(limit)
            .map(\.latest)
    }

    /// The most recent expense with this name, ignoring case and spaces at the ends.
    static func lastUse(of name: String, in history: [Expense]) -> Expense? {
        let key = name.trimmingCharacters(in: .whitespaces).lowercased()
        guard !key.isEmpty else { return nil }
        return history
            .filter { $0.title.trimmingCharacters(in: .whitespaces).lowercased() == key }
            .max { $0.date < $1.date }
    }

    /// "5" for 5.00, "18.50" otherwise.
    static func text(for amount: Double) -> String {
        let s = String(format: "%.2f", amount)
        return s.hasSuffix(".00") ? String(s.dropLast(3)) : s
    }

    /// Keeps digits and a single decimal point (a typed comma counts as the point).
    static func numbersOnly(_ s: String) -> String {
        var out = "", seenPoint = false
        for ch in s {
            if ch.isASCII, ch.isNumber { out.append(ch) }
            else if (ch == "." || ch == ","), !seenPoint { out.append("."); seenPoint = true }
        }
        return out
    }
}
