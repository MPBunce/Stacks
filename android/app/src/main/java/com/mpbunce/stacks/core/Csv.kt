package com.mpbunce.stacks.core

import java.time.LocalDate
import java.time.LocalDateTime
import java.time.format.DateTimeFormatter
import java.time.format.ResolverStyle
import java.util.Locale
import kotlin.math.abs

/**
 * Reads a bank's CSV export (or Stacks' own) into spending rows. Works across common bank layouts:
 * one signed Amount column or separate Debit/Credit columns, US or European dates and numbers.
 */
object CsvImport {
    data class Row(
        val date: Long, val title: String,
        /** Always positive. */
        val amount: Double,
        /** Money out (spending). Money in (pay, refunds) isn't imported. */
        val isSpending: Boolean,
        val budgetName: String? = null, val note: String = "",
    )

    class Result(val rows: List<Row>, val skipped: Int, val hasBudgetColumn: Boolean) {
        val spending: List<Row> get() = rows.filter { it.isSpending }
    }

    enum class Failure { Empty, NoDateColumn, NoAmountColumn }
    class ImportException(val failure: Failure) : Exception(failure.name)

    fun parse(text: String): Result {
        val table = records(text).filter { r -> !r.all { it.isBlank() } }
        if (table.size < 2) throw ImportException(Failure.Empty)
        val header = table.first()
        val names = header.map { it.lowercase().trim() }
        fun column(keys: List<String>): Int? = names.indexOfFirst { n -> keys.any { n.contains(it) } }.takeIf { it >= 0 }

        // English first, then common European bank headers (Dutch, German, Spanish, French).
        val dateCol = column(listOf("date", "posted", "datum", "fecha")) ?: throw ImportException(Failure.NoDateColumn)
        val titleCol = column(
            listOf("description", "payee", "merchant", "name", "details", "narrative", "memo", "title",
                "omschrijving", "beschreibung", "verwendungszweck", "concepto", "libellé"),
        )
        val budgetCol = names.indexOf("budget").takeIf { it >= 0 }
        val noteCol = names.indexOf("note").takeIf { it >= 0 }
        val amountCol = column(listOf("amount", "value", "bedrag", "betrag", "importe", "montant"))
        val debitCol = column(listOf("debit", "withdrawal", "money out", "paid out"))
        val creditCol = column(listOf("credit", "deposit", "money in", "paid in"))
        if (amountCol == null && debitCol == null) throw ImportException(Failure.NoAmountColumn)

        val body = table.drop(1)
        val dateFormat = bestDateFormat(body.mapNotNull { it.getOrNull(dateCol) })
        // A single signed column: whichever sign is more common is spending (most rows are spending).
        // Stacks' own export has a Budget column and lists spending as positive.
        val signed = amountCol?.let { c -> body.mapNotNull { number(it.getOrNull(c) ?: "") } } ?: emptyList()
        val negativeIsSpending = budgetCol == null && signed.count { it < 0 } >= signed.count { it > 0 }

        val rows = ArrayList<Row>()
        var skipped = 0
        for (r in body) {
            val raw = r.getOrNull(dateCol)
            val date = if (raw != null && dateFormat != null) parseDate(raw, dateFormat) else null
            if (date == null) { skipped++; continue }
            var amount: Double? = null
            var spending = true
            val d = debitCol?.let { number(r.getOrNull(it) ?: "") }
            val c = creditCol?.let { number(r.getOrNull(it) ?: "") }
            val a = amountCol?.let { number(r.getOrNull(it) ?: "") }
            if (d != null && d != 0.0) amount = abs(d)
            else if (c != null && c != 0.0) { amount = abs(c); spending = false }
            else if (a != null && a != 0.0) { amount = abs(a); spending = if (negativeIsSpending) a < 0 else a > 0 }
            if (amount == null) { skipped++; continue }
            val title = titleCol?.let { r.getOrNull(it) }?.trim().orEmpty()
            rows.add(
                Row(date, title.ifEmpty { "Imported" }, amount, spending,
                    budgetCol?.let { r.getOrNull(it) }?.takeIf { it.isNotEmpty() }, noteCol?.let { r.getOrNull(it) } ?: ""),
            )
        }
        return Result(rows, skipped, budgetCol != null)
    }

    /** Splits CSV text into records, honouring quotes (commas, quotes and newlines inside fields). */
    fun records(raw: String): List<List<String>> {
        val text = raw.replace("\r\n", "\n")
        val firstLine = text.substringBefore('\n')
        val delimiter = if (firstLine.count { it == ';' } > firstLine.count { it == ',' }) ';' else ','
        val out = ArrayList<List<String>>()
        var row = ArrayList<String>()
        val field = StringBuilder()
        var quoted = false
        var i = 0
        while (i < text.length) {
            val c = text[i]
            if (quoted) {
                if (c == '"') {
                    if (i + 1 < text.length && text[i + 1] == '"') { field.append('"'); i++ } else quoted = false
                } else field.append(c)
            } else if (c == '"') quoted = true
            else if (c == delimiter) { row.add(field.toString()); field.clear() }
            else if (c == '\n' || c == '\r') { row.add(field.toString()); out.add(row); row = ArrayList(); field.clear() }
            else field.append(c)
            i++
        }
        if (field.isNotEmpty() || row.isNotEmpty()) { row.add(field.toString()); out.add(row) }
        return out
    }

    /** "1,234.56", "-12.50", "(12.50)", "$12", "1.234,56", "12,50 €" → number. */
    fun number(raw: String): Double? {
        var s = raw.trim()
        if (s.isEmpty()) return null
        var negative = false
        if (s.startsWith("(") && s.endsWith(")")) negative = true
        if (s.contains("-") || s.contains("−")) negative = true
        s = s.filter { it.isDigit() || it == '.' || it == ',' }
        val lastDot = s.lastIndexOf('.')
        val lastComma = s.lastIndexOf(',')
        s = if (lastDot >= 0 && lastComma >= 0) {
            if (lastComma > lastDot) s.replace(".", "").replace(",", ".") else s.replace(",", "")
        } else if (lastComma >= 0 && s.length - lastComma == 3) {
            s.replace(",", ".") // "12,50": a decimal comma
        } else s.replace(",", "")
        val v = s.toDoubleOrNull() ?: return null
        return if (negative) -v else v
    }

    val dateFormats = listOf(
        "yyyy-MM-dd", "MM/dd/yyyy", "dd/MM/yyyy", "MM/dd/yy", "dd/MM/yy", "dd.MM.yyyy", "yyyy/MM/dd",
        "dd-MM-yyyy", "MM-dd-yyyy", "d MMM yyyy", "MMM d, yyyy", "yyyy-MM-dd'T'HH:mm:ss",
    )

    /** The format that reads the most dates (so 13/02/2026 rules out month-first). */
    fun bestDateFormat(samples: List<String>): String? {
        val sample = samples.take(200)
        var best: Pair<String, Int>? = null
        for (f in dateFormats) { // in order, so ties go to the more common format
            val n = sample.count { parseDate(it, f) != null }
            if (n > (best?.second ?: 0)) best = f to n
        }
        return best?.first
    }

    private val formatters = HashMap<String, DateTimeFormatter>()

    fun parseDate(raw: String, format: String): Long? {
        val f = synchronized(formatters) {
            formatters.getOrPut(format) {
                DateTimeFormatter.ofPattern(format.replace("y", "u"), Locale.US).withResolverStyle(ResolverStyle.STRICT)
            }
        }
        val s = raw.trim()
        val text = if (format.contains("T") || format.contains(" ")) s else s.takeWhile { it != ' ' }
        return try {
            val day = if (format.contains("HH")) LocalDateTime.parse(text, f).toLocalDate() else LocalDate.parse(text, f)
            day.atStartOfDay(Cal.zone).toInstant().toEpochMilli()
        } catch (e: Exception) {
            null
        }
    }
}

/** Builds a CSV of every expense. */
object CsvExport {
    fun escape(s: String): String =
        if (s.any { it == ',' || it == '"' || it == '\n' }) "\"" + s.replace("\"", "\"\"") + "\"" else s

    fun csv(ledger: Ledger): String {
        val lines = ArrayList<String>()
        lines.add("Date,Name,Note,Budget,Subcategory,Amount,Currency")
        for (e in ledger.expenses.sortedBy { it.date }) {
            lines.add(
                listOf(
                    Cal.at(e.date).toLocalDate().toString(),
                    escape(e.title), escape(e.note),
                    escape(ledger.budget(e.budgetId)?.name ?: ""),
                    escape(ledger.subcategory(e.subcategoryId)?.name ?: ""),
                    String.format(Locale.US, "%.2f", e.amount),
                    Currency.code,
                ).joinToString(","),
            )
        }
        return lines.joinToString("\n") + "\n"
    }
}
