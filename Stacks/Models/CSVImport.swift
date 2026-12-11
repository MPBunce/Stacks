import Foundation

/// Reads a bank's CSV export (or Stacks' own) into spending rows. Works across common bank layouts:
/// one signed Amount column or separate Debit/Credit columns, US or European dates and numbers.
enum CSVImport {
    struct Row: Equatable {
        var date: Date
        var title: String
        /// Always positive.
        var amount: Double
        /// Money out (spending). Money in (pay, refunds) isn't imported.
        var isSpending: Bool
        var budgetName: String?
        var note: String = ""
    }

    struct Result {
        var rows: [Row]
        var skipped: Int
        var hasBudgetColumn: Bool
        var spending: [Row] { rows.filter(\.isSpending) }
    }

    enum Failure: Error, Equatable { case empty, noDateColumn, noAmountColumn }

    static func parse(_ text: String) throws -> Result {
        let table = records(text).filter { !$0.allSatisfy { $0.trimmingCharacters(in: .whitespaces).isEmpty } }
        guard let header = table.first, table.count > 1 else { throw Failure.empty }
        let names = header.map { $0.lowercased().trimmingCharacters(in: .whitespaces) }
        func column(_ keys: [String]) -> Int? { names.firstIndex { n in keys.contains { n.contains($0) } } }

        // English first, then common European bank headers (Dutch, German, Spanish, French).
        guard let dateCol = column(["date", "posted", "datum", "fecha"]) else { throw Failure.noDateColumn }
        let titleCol = column(["description", "payee", "merchant", "name", "details", "narrative", "memo", "title",
                               "omschrijving", "beschreibung", "verwendungszweck", "concepto", "libellé"])
        let budgetCol = names.firstIndex(of: "budget")
        let noteCol = names.firstIndex(of: "note")
        let amountCol = column(["amount", "value", "bedrag", "betrag", "importe", "montant"])
        let debitCol = column(["debit", "withdrawal", "money out", "paid out"])
        let creditCol = column(["credit", "deposit", "money in", "paid in"])
        guard amountCol != nil || debitCol != nil else { throw Failure.noAmountColumn }

        let body = Array(table.dropFirst())
        let dateFormat = bestDateFormat(body.compactMap { $0[safe: dateCol] })
        // A single signed column: whichever sign is more common is spending (most rows are spending).
        // Stacks' own export has a Budget column and lists spending as positive.
        let signed = amountCol.map { c in body.compactMap { number($0[safe: c] ?? "") } } ?? []
        let negativeIsSpending = budgetCol == nil && signed.filter { $0 < 0 }.count >= signed.filter { $0 > 0 }.count

        var rows: [Row] = [], skipped = 0
        for r in body {
            guard let raw = r[safe: dateCol], let format = dateFormat, let date = parseDate(raw, format) else { skipped += 1; continue }
            var amount: Double?, spending = true
            if let d = debitCol, let v = number(r[safe: d] ?? ""), v != 0 {
                amount = abs(v)
            } else if let c = creditCol, let v = number(r[safe: c] ?? ""), v != 0 {
                amount = abs(v); spending = false
            } else if let a = amountCol, let v = number(r[safe: a] ?? ""), v != 0 {
                amount = abs(v); spending = negativeIsSpending ? v < 0 : v > 0
            }
            guard let amount else { skipped += 1; continue }
            let title = titleCol.flatMap { r[safe: $0] }?.trimmingCharacters(in: .whitespaces) ?? ""
            rows.append(Row(date: date, title: title.isEmpty ? "Imported" : title, amount: amount, isSpending: spending,
                            budgetName: budgetCol.flatMap { r[safe: $0] }.flatMap { $0.isEmpty ? nil : $0 },
                            note: noteCol.flatMap { r[safe: $0] } ?? ""))
        }
        return Result(rows: rows, skipped: skipped, hasBudgetColumn: budgetCol != nil)
    }

    /// Splits CSV text into records, honouring quotes (commas, quotes and newlines inside fields).
    static func records(_ text: String) -> [[String]] {
        let delimiter: Character = text.prefix(while: { $0 != "\n" }).filter { $0 == ";" }.count >
            text.prefix(while: { $0 != "\n" }).filter { $0 == "," }.count ? ";" : ","
        var out: [[String]] = [], row: [String] = [], field = "", quoted = false
        var chars = text.replacingOccurrences(of: "\r\n", with: "\n").makeIterator()
        var pending: Character? = nil
        while let c = pending ?? chars.next() {
            pending = nil
            if quoted {
                if c == "\"" {
                    if let n = chars.next() { if n == "\"" { field.append("\"") } else { quoted = false; pending = n } }
                    else { quoted = false }
                } else { field.append(c) }
            } else if c == "\"" { quoted = true }
            else if c == delimiter { row.append(field); field = "" }
            else if c == "\n" || c == "\r" { row.append(field); out.append(row); row = []; field = "" }
            else { field.append(c) }
        }
        if !field.isEmpty || !row.isEmpty { row.append(field); out.append(row) }
        return out
    }

    /// "1,234.56", "-12.50", "(12.50)", "$12", "1.234,56", "12,50 €" → number.
    static func number(_ raw: String) -> Double? {
        var s = raw.trimmingCharacters(in: .whitespaces)
        guard !s.isEmpty else { return nil }
        var negative = false
        if s.hasPrefix("(") && s.hasSuffix(")") { negative = true }
        if s.contains("-") || s.contains("−") { negative = true }
        s = String(s.filter { $0.isNumber || $0 == "." || $0 == "," })
        if let lastDot = s.lastIndex(of: "."), let lastComma = s.lastIndex(of: ",") {
            s = lastComma > lastDot ? s.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
                                    : s.replacingOccurrences(of: ",", with: "")
        } else if let comma = s.lastIndex(of: ","), s.distance(from: comma, to: s.endIndex) == 3 {
            s = s.replacingOccurrences(of: ",", with: ".")   // "12,50": a decimal comma
        } else {
            s = s.replacingOccurrences(of: ",", with: "")
        }
        guard let v = Double(s) else { return nil }
        return negative ? -v : v
    }

    static let dateFormats = ["yyyy-MM-dd", "MM/dd/yyyy", "dd/MM/yyyy", "MM/dd/yy", "dd/MM/yy", "dd.MM.yyyy",
                              "yyyy/MM/dd", "dd-MM-yyyy", "MM-dd-yyyy", "d MMM yyyy", "MMM d, yyyy", "yyyy-MM-dd'T'HH:mm:ss"]

    /// The format that reads the most dates (so 13/02/2026 rules out month-first).
    static func bestDateFormat(_ samples: [String]) -> String? {
        let sample = Array(samples.prefix(200))
        var best: (format: String, count: Int)?
        for f in dateFormats {   // in order, so ties go to the more common format
            let n = sample.filter { parseDate($0, f) != nil }.count
            if n > (best?.count ?? 0) { best = (f, n) }
        }
        return best?.format
    }

    /// DateFormatter is slow to make, so one per format is kept. Behind a lock: imports and tests can run at once.
    private static var formatters: [String: DateFormatter] = [:]
    private static let lock = NSLock()

    static func parseDate(_ raw: String, _ format: String) -> Date? {
        lock.lock()
        defer { lock.unlock() }
        let f = formatters[format] ?? {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = format
            f.isLenient = false
            formatters[format] = f
            return f
        }()
        let s = raw.trimmingCharacters(in: .whitespaces)
        return f.date(from: format.contains("T") ? s : String(s.prefix(while: { $0 != " " || format.contains(" ") })))
    }
}

private extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}
