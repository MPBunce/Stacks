import SwiftData
import SwiftUI


enum RepeatFrequency: String, CaseIterable, Identifiable {
    case weekly, biweekly, monthly
    var id: String { rawValue }

    var title: String {
        switch self {
        case .weekly: "Weekly"
        case .biweekly: "Every 2 weeks"
        case .monthly: "Monthly"
        }
    }

    /// The nth occurrence counted from `start` (n = 0 is the start date itself).
    /// Computed from the start date each time so month-end dates (e.g. the 31st) don't drift.
    func occurrence(_ n: Int, from start: Date) -> Date {
        let cal = Calendar.current
        switch self {
        case .weekly: return cal.date(byAdding: .day, value: 7 * n, to: start) ?? start
        case .biweekly: return cal.date(byAdding: .day, value: 14 * n, to: start) ?? start
        case .monthly: return cal.date(byAdding: .month, value: n, to: start) ?? start
        }
    }
}

/// A repeating charge (rent, subscriptions). Real `Expense`s are generated from it as each due date passes.
@Model
final class RecurringExpense {
    var title: String = ""
    var amount: Double = 0
    var frequencyRaw: String = "monthly"
    var startDate: Date = Date.now
    /// How many occurrences have already been turned into expenses.
    var generatedCount: Int = 0
    var budget: Budget?
    var subcategory: Subcategory?
    var note: String = ""
    /// Paused items create nothing; resuming skips the dates that passed while paused.
    var isPaused: Bool = false
    /// Same on every device, so the expenses it makes can be matched up after an iCloud sync.
    var uid: String = ""

    /// `uid`, or for items made before it existed, one worked out from fields every device shares.
    var stableID: String {
        uid.isEmpty ? "\(Int(startDate.timeIntervalSince1970))|\(frequencyRaw)|\(amount)|\(title)|\(budget?.name ?? "")" : uid
    }

    /// Identifies one occurrence: the same on every device.
    func occurrenceKey(_ due: Date) -> String { "\(stableID)@\(Int(due.timeIntervalSince1970))" }

    init(title: String, amount: Double, frequency: RepeatFrequency, startDate: Date = .now, budget: Budget?, subcategory: Subcategory? = nil, note: String = "") {
        self.note = note
        self.title = title
        self.amount = amount
        self.frequencyRaw = frequency.rawValue
        self.startDate = Calendar.current.startOfDay(for: startDate)
        self.generatedCount = 0
        self.uid = UUID().uuidString
        self.budget = budget
        self.subcategory = subcategory
    }

    var frequency: RepeatFrequency { RepeatFrequency(rawValue: frequencyRaw) ?? .monthly }
    var nextDue: Date { frequency.occurrence(generatedCount, from: startDate) }

    /// Switches how often it repeats, keeping the next due date where it is.
    func change(to newFrequency: RepeatFrequency) {
        guard newFrequency != frequency else { return }
        startDate = nextDue
        generatedCount = 0
        frequencyRaw = newFrequency.rawValue
    }

    func setPaused(_ paused: Bool, now: Date = .now) {
        guard paused != isPaused else { return }
        isPaused = paused
        // Resuming: move past anything that came due while paused, so nothing back-fills.
        if !paused {
            var guardCount = 0
            while nextDue <= now, guardCount < 400 { generatedCount += 1; guardCount += 1 }
        }
    }
}

enum RecurringEngine {
    /// Creates an expense for every occurrence that has come due. Safe to call repeatedly.
    static func process(in context: ModelContext, now: Date = .now) {
        guard let items = try? context.fetch(FetchDescriptor<RecurringExpense>()) else { return }
        for item in items where !item.isPaused {
            // Older items: pin the shared ID now, before anything (like a frequency change) moves startDate.
            if item.uid.isEmpty { item.uid = item.stableID }
            var created = 0
            while item.nextDue <= now, created < 400 {
                let made = Expense(title: item.title, amount: item.amount, date: item.nextDue, budget: item.budget, subcategory: item.subcategory, note: item.note)
                made.recurringKey = item.occurrenceKey(item.nextDue)
                context.insert(made)
                item.generatedCount += 1
                created += 1
            }
        }
        try? context.save()
    }
}
