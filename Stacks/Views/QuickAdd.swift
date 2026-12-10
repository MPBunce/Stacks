import Foundation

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
