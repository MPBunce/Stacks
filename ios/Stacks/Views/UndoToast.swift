import SwiftData
import SwiftUI

/// A short "Deleted · UNDO" bar shown after a delete, so a stray tap is never permanent.
@Observable
final class UndoToast {
    static let shared = UndoToast()

    private(set) var message: String?
    private var undo: (() -> Void)?
    private var token = 0

    func show(_ message: String, undo: @escaping () -> Void) {
        self.message = message
        self.undo = undo
        token += 1
        let current = token
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self] in
            guard let self, self.token == current else { return }
            withAnimation { self.clear() }
        }
    }

    func performUndo() {
        undo?()
        withAnimation { clear() }
    }

    private func clear() {
        message = nil
        undo = nil
    }
}

struct UndoBanner: View {
    private var toast = UndoToast.shared

    var body: some View {
        if let message = toast.message {
            HStack {
                Text(message).font(Look.font(12)).foregroundStyle(Look.style == .pixel ? Look.panel : Look.bg).lineLimit(1)
                Spacer()
                Button("Undo") { toast.performUndo() }
                    .buttonStyle(SmallButtonStyle())
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(Look.style == .pixel ? Look.edge : Look.ink,
                        in: RoundedRectangle(cornerRadius: Look.style.radius, style: .continuous))
            .padding(.horizontal, 16).padding(.vertical, 8)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}

// MARK: - Deleting with undo

extension Expense {
    func deleteWithUndo(in context: ModelContext) {
        let (title, amount, date, budget, sub, note, goal, key) = (self.title, self.amount, self.date, self.budget, self.subcategory, self.note, self.goal, self.recurringKey)
        context.delete(self)
        try? context.save()
        withAnimation {
            UndoToast.shared.show("\(title.isEmpty ? "Expense" : title) deleted") {
                let restored = Expense(title: title, amount: amount, date: date,
                                       budget: budget?.modelContext == nil ? nil : budget,
                                       subcategory: sub?.modelContext == nil ? nil : sub, note: note,
                                       goal: goal?.modelContext == nil ? nil : goal)
                restored.recurringKey = key
                context.insert(restored)
                try? context.save()
            }
        }
    }
}

extension Subcategory {
    func deleteWithUndo(in context: ModelContext) {
        let (name, limit, createdAt, budget) = (self.name, self.limit, self.createdAt, self.budget)
        let expenses = self.expenseList, recurring = self.recurringList
        context.delete(self)
        try? context.save()
        withAnimation {
            UndoToast.shared.show("\(name) deleted") {
                guard budget?.modelContext != nil else { return }
                let restored = Subcategory(name: name, limit: limit, budget: budget)
                restored.createdAt = createdAt
                context.insert(restored)
                for e in expenses where e.modelContext != nil { e.subcategory = restored }
                for r in recurring where r.modelContext != nil { r.subcategory = restored }
                try? context.save()
            }
        }
    }
}

extension RecurringExpense {
    func deleteWithUndo(in context: ModelContext) {
        let copy = (title, amount, frequency, startDate, generatedCount, budget, subcategory, note, isPaused, stableID)
        context.delete(self)
        try? context.save()
        withAnimation {
            UndoToast.shared.show("Stopped \(copy.0.isEmpty ? "repeating" : copy.0)") {
                let restored = RecurringExpense(title: copy.0, amount: copy.1, frequency: copy.2, startDate: copy.3,
                                                budget: copy.5?.modelContext == nil ? nil : copy.5,
                                                subcategory: copy.6?.modelContext == nil ? nil : copy.6, note: copy.7)
                restored.generatedCount = copy.4
                restored.isPaused = copy.8
                restored.uid = copy.9
                context.insert(restored)
                try? context.save()
            }
        }
    }
}
