import Foundation

/// A value that changes over time, month by month: budget limits and monthly income.
/// Past months keep the value they had, so editing a budget today never rewrites history
/// (or takes back XP earned for months that were on plan).
///
/// Stored as text like `"000000:400;202603:300"`: each entry is the month (yyyyMM) a value
/// took effect. `000000` stands for "every month before the first change".
struct PlanHistory: Equatable {
    private(set) var entries: [(month: Int, value: Double)]

    static func == (a: PlanHistory, b: PlanHistory) -> Bool {
        a.entries.map(\.month) == b.entries.map(\.month) && a.entries.map(\.value) == b.entries.map(\.value)
    }

    init(_ text: String) {
        entries = text.split(separator: ";").compactMap { part in
            let bits = part.split(separator: ":")
            guard bits.count == 2, let m = Int(bits[0]), let v = Double(bits[1]) else { return nil }
            return (m, v)
        }
        .sorted { $0.month < $1.month }
    }

    var text: String { entries.map { "\(String(format: "%06d", $0.month)):\($0.value)" }.joined(separator: ";") }

    static func key(for date: Date, calendar: Calendar = .current) -> Int {
        let c = calendar.dateComponents([.year, .month], from: date)
        return (c.year ?? 0) * 100 + (c.month ?? 0)
    }

    /// The value in effect during `month`, or `current` if nothing was ever recorded.
    func value(in month: Date, current: Double) -> Double {
        let k = Self.key(for: month)
        return entries.last(where: { $0.month <= k })?.value ?? current
    }

    /// Records a change from `old` to `new`, taking effect from the month of `now`.
    mutating func change(from old: Double, to new: Double, now: Date = .now) {
        guard old != new else { return }
        let k = Self.key(for: now)
        if entries.isEmpty { entries = [(0, old)] }
        entries.removeAll { $0.month == k }
        entries.append((k, new))
        entries.sort { $0.month < $1.month }
    }
}

extension Budget {
    /// This budget's limit as it was during `month`.
    func limit(in month: Date) -> Double { PlanHistory(limitLog).value(in: month, current: limit) }

    /// Changes the limit from this month on. Earlier months keep their old limit.
    func setLimit(_ newLimit: Double, now: Date = .now) {
        var history = PlanHistory(limitLog)
        history.change(from: limit, to: newLimit, now: now)
        limitLog = history.text
        limit = newLimit
    }
}

/// Monthly take-home pay, kept in settings (synced through iCloud by ``CloudSettings``).
enum IncomeStore {
    static let key = "monthlyIncome"
    static let logKey = "incomeLog"

    static var current: Double { UserDefaults.standard.double(forKey: key) }

    /// Income as it was during `month`. `current` is the live value from `@AppStorage`.
    static func income(in month: Date, current: Double) -> Double {
        PlanHistory(UserDefaults.standard.string(forKey: logKey) ?? "").value(in: month, current: current)
    }

    /// Changes income from this month on. Earlier months keep their old income.
    static func set(_ newIncome: Double, now: Date = .now) {
        let defaults = UserDefaults.standard
        var history = PlanHistory(defaults.string(forKey: logKey) ?? "")
        history.change(from: defaults.double(forKey: key), to: newIncome, now: now)
        defaults.set(history.text, forKey: logKey)
        defaults.set(newIncome, forKey: key)
    }
}
