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
            Text(goal.isDebt ? "\(goal.remaining.money) left to pay of \(goal.target.money)"
                 : "\(goal.saved.money) of \(goal.target.money)")
                .font(Look.font(11, weight: .medium)).foregroundStyle(Look.dim).sentence()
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

    private var history: [Expense] { goal.saveList.sorted { $0.date > $1.date } }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                HStack {
                    BackButton()
                    Spacer()
                    ShareButton(card: .goal(goal)).padding(.trailing, 12)
                    Button("Edit") { showEdit = true }.font(Look.font(13)).foregroundStyle(Look.accentOnBg)
                }
                VStack(spacing: 10) {
                    Image(systemName: goal.symbol).font(.system(size: 30, weight: .semibold)).foregroundStyle(Look.accentOnBg)
                    Text(goal.name).font(Look.font(22)).foregroundStyle(Look.heading).multilineTextAlignment(.center)
                    Text((goal.isDebt ? goal.remaining : goal.saved).money).font(Look.font(38)).foregroundStyle(Look.ink).minimumScaleFactor(0.5).lineLimit(1)
                    Text(goal.isDebt ? "left of \(goal.target.money) · \(Int((min(goal.progress, 1) * 100).rounded()))% paid off"
                         : "of \(goal.target.money) · \(Int((min(goal.progress, 1) * 100).rounded()))%")
                        .font(Look.font(13, weight: .medium)).foregroundStyle(Look.dim).sentence()
                    ProgressBar(progress: min(goal.progress, 1), neutral: true, height: 14)
                }
                .card()
                plan
                Button(goal.isDone ? goal.doneText : goal.addVerb) { showAdd = true }
                    .buttonStyle(PrimaryButtonStyle())
                VStack(alignment: .leading, spacing: 10) {
                    SectionLabel(text: goal.historyTitle)
                    if history.isEmpty {
                        Text(goal.isDebt ? "No payments yet. Every one earns XP." : "Nothing yet. Your first save gets this started.")
                            .font(Look.font(12, weight: .medium)).foregroundStyle(Look.dim).sentence()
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
        .confirmationDialog(goal.isDebt ? "Delete this debt? Its payments stay in your history." : "Delete this goal? Its saves stay in your savings.", isPresented: $confirmDelete, titleVisibility: .visible) {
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
                    line(goal.isDebt ? "Pay each week" : "Save each week", weekly.money)
                    line("To finish by", deadline.formatted(.dateTime.month(.abbreviated).day().year()))
                }
                if let finish = goal.projectedFinish() {
                    line("At your pace", finish.formatted(.dateTime.month(.wide).year()))
                }
                line(goal.isDebt ? "Still owed" : "Still to go", goal.remaining.money)
                if goal.monthlyInterest > 0 {
                    line("Interest a month", "≈ " + goal.monthlyInterest.money)
                }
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
