package com.mpbunce.stacks.core

import androidx.room.Entity
import androidx.room.Ignore
import androidx.room.PrimaryKey
import java.time.Instant
import java.time.ZoneId
import java.time.ZonedDateTime
import java.time.temporal.WeekFields
import java.util.Locale
import java.text.NumberFormat

/** Calendar helpers. Dates are epoch milliseconds throughout. */
object Cal {
    var zone: ZoneId = ZoneId.systemDefault()
    var week: WeekFields = WeekFields.of(Locale.getDefault())

    fun now(): Long = System.currentTimeMillis()
    fun at(ms: Long): ZonedDateTime = Instant.ofEpochMilli(ms).atZone(zone)
    fun startOfDay(ms: Long): Long = at(ms).toLocalDate().atStartOfDay(zone).toInstant().toEpochMilli()
    fun startOfMonth(ms: Long): Long = at(ms).toLocalDate().withDayOfMonth(1).atStartOfDay(zone).toInstant().toEpochMilli()
    fun startOfWeek(ms: Long): Long =
        at(ms).with(week.dayOfWeek(), 1).toLocalDate().atStartOfDay(zone).toInstant().toEpochMilli()
    fun addDays(ms: Long, n: Int): Long = at(ms).plusDays(n.toLong()).toInstant().toEpochMilli()
    fun addWeeks(ms: Long, n: Int): Long = addDays(ms, 7 * n)
    fun addMonths(ms: Long, n: Int): Long = at(ms).plusMonths(n.toLong()).toInstant().toEpochMilli()
    fun daysInMonth(ms: Long): Int = at(ms).toLocalDate().lengthOfMonth()
    fun dayOfMonth(ms: Long): Int = at(ms).dayOfMonth
    fun isInMonth(ms: Long, month: Long): Boolean = startOfMonth(ms) == startOfMonth(month)
    fun monthKey(ms: Long): Int = at(ms).let { it.year * 100 + it.monthValue }
    fun currentMonth(): Long = startOfMonth(now())
    fun isCurrent(month: Long): Boolean = month >= currentMonth()
}

enum class BudgetCategory(val raw: String, val title: String) {
    Expenses("expenses", "Expenses"), Fun("fun", "Fun money"), Savings("savings", "Savings");

    val isSavings: Boolean get() = this == Savings

    companion object {
        fun fromRaw(raw: String) = values().firstOrNull { it.raw == raw } ?: Expenses
    }
}

@Entity(tableName = "budget")
class Budget {
    @PrimaryKey(autoGenerate = true) var id: Long = 0
    var name: String = ""
    var categoryRaw: String = "expenses"

    /** The limit from this month on. Past months: see [limitIn] and [limitLog]. */
    var limit: Double = 0.0
    var limitLog: String = ""
    var createdAt: Long = 0

    constructor()

    @Ignore
    constructor(name: String, category: BudgetCategory, limit: Double) {
        this.name = name; categoryRaw = category.raw; this.limit = limit; createdAt = Cal.now()
    }

    val category: BudgetCategory get() = BudgetCategory.fromRaw(categoryRaw)

    /** This budget's limit as it was during [month]. */
    fun limitIn(month: Long): Double = PlanHistory(limitLog).value(month, limit)

    /** Changes the limit from this month on. Earlier months keep their old limit. */
    fun setLimit(newLimit: Double, now: Long = Cal.now()) {
        val history = PlanHistory(limitLog)
        history.change(limit, newLimit, now)
        limitLog = history.text
        limit = newLimit
    }
}

@Entity(tableName = "expense")
class Expense {
    @PrimaryKey(autoGenerate = true) var id: Long = 0
    var title: String = ""
    var amount: Double = 0.0
    var date: Long = 0
    var budgetId: Long? = null
    var subcategoryId: Long? = null
    var note: String = ""

    /** The savings goal this save went toward, if any. */
    var goalId: Long? = null

    /** Set on entries a repeating expense made: which item and which occurrence. */
    var recurringKey: String = ""

    constructor()

    @Ignore
    constructor(
        title: String, amount: Double, date: Long = Cal.now(), budgetId: Long?, subcategoryId: Long? = null,
        note: String = "", goalId: Long? = null,
    ) {
        this.title = title; this.amount = amount; this.date = date; this.budgetId = budgetId
        this.subcategoryId = subcategoryId; this.note = note; this.goalId = goalId
    }
}

/** A slice of a budget, like "Emergency" inside Savings. A limit of 0 means no cap. */
@Entity(tableName = "subcategory")
class Subcategory {
    @PrimaryKey(autoGenerate = true) var id: Long = 0
    var name: String = ""
    var limit: Double = 0.0
    var createdAt: Long = 0
    var budgetId: Long = 0

    constructor()

    @Ignore
    constructor(name: String, limit: Double = 0.0, budgetId: Long) {
        this.name = name; this.limit = limit; this.budgetId = budgetId; createdAt = Cal.now()
    }

    companion object {
        fun suggestions(category: BudgetCategory): List<String> = when (category) {
            BudgetCategory.Expenses -> listOf("Rent", "Groceries", "Bills", "Transport")
            BudgetCategory.Fun -> listOf("Eating Out", "Games", "Hobbies", "Trips")
            BudgetCategory.Savings -> listOf("Emergency", "Investments", "Goals", "Retirement")
        }
    }
}

/** Something to save toward, or a debt to pay down. */
@Entity(tableName = "goal")
class SavingsGoal {
    @PrimaryKey(autoGenerate = true) var id: Long = 0
    var name: String = ""
    var target: Double = 0.0
    var symbol: String = "⭐"
    var createdAt: Long = 0
    var deadline: Long? = null
    var isDebt: Boolean = false

    /** Yearly interest in percent, for debts. */
    var apr: Double = 0.0

    constructor()

    @Ignore
    constructor(name: String, target: Double, symbol: String = "⭐", deadline: Long? = null) {
        this.name = name; this.target = target; this.symbol = symbol; this.deadline = deadline; createdAt = Cal.now()
    }

    val progressNoun: String get() = if (isDebt) "paid off" else "saved"
    val addVerb: String get() = if (isDebt) "Make a payment" else "Add to goal"
    val doneText: String get() = if (isDebt) "Paid off!" else "Goal reached"

    companion object {
        val symbols = listOf("⭐", "✈️", "🚗", "🏠", "🛡️", "🎁", "🎓", "❤️", "🎮", "💻", "🐾", "🏖️")
        val debtSymbols = listOf("💳", "🚗", "🏠", "🎓", "🏥", "📱", "🏦", "👥")
    }
}

enum class RepeatFrequency(val raw: String, val title: String) {
    Weekly("weekly", "Weekly"), Biweekly("biweekly", "Every 2 weeks"), Monthly("monthly", "Monthly");

    /** The nth occurrence counted from [start] (n = 0 is the start date itself). Computed from the start each time so month-end dates don't drift. */
    fun occurrence(n: Int, start: Long): Long = when (this) {
        Weekly -> Cal.addDays(start, 7 * n)
        Biweekly -> Cal.addDays(start, 14 * n)
        Monthly -> Cal.addMonths(start, n)
    }

    companion object {
        fun fromRaw(raw: String) = values().firstOrNull { it.raw == raw } ?: Monthly
    }
}

/** A repeating charge (rent, subscriptions). Real expenses are generated from it as each due date passes. */
@Entity(tableName = "recurring")
class RecurringExpense {
    @PrimaryKey(autoGenerate = true) var id: Long = 0
    var title: String = ""
    var amount: Double = 0.0
    var frequencyRaw: String = "monthly"
    var startDate: Long = 0
    var generatedCount: Int = 0
    var budgetId: Long? = null
    var subcategoryId: Long? = null
    var note: String = ""
    var isPaused: Boolean = false
    var uid: String = ""

    constructor()

    @Ignore
    constructor(
        title: String, amount: Double, frequency: RepeatFrequency, startDate: Long = Cal.now(),
        budgetId: Long?, subcategoryId: Long? = null, note: String = "",
    ) {
        this.title = title; this.amount = amount; frequencyRaw = frequency.raw
        this.startDate = Cal.startOfDay(startDate); this.budgetId = budgetId
        this.subcategoryId = subcategoryId; this.note = note
        uid = java.util.UUID.randomUUID().toString()
    }

    var frequency: RepeatFrequency
        get() = RepeatFrequency.fromRaw(frequencyRaw)
        set(v) {
            frequencyRaw = v.raw
        }

    val nextDue: Long get() = frequency.occurrence(generatedCount, startDate)

    fun occurrenceKey(due: Long): String = "$uid@${due / 1000}"

    /** Switches how often it repeats, keeping the next due date where it is. */
    fun change(to: RepeatFrequency) {
        if (to == frequency) return
        startDate = nextDue
        generatedCount = 0
        frequency = to
    }

    fun setPaused(paused: Boolean, now: Long = Cal.now()) {
        if (paused == isPaused) return
        isPaused = paused
        // Resuming: move past anything that came due while paused, so nothing back-fills.
        if (!paused) {
            var guard = 0
            while (nextDue <= now && guard < 400) { generatedCount += 1; guard += 1 }
        }
    }
}

object RecurringEngine {
    /** The expenses for every occurrence that has come due. Advances each item's counter. Safe to call repeatedly. */
    fun process(items: List<RecurringExpense>, now: Long = Cal.now()): List<Expense> {
        val made = ArrayList<Expense>()
        for (item in items) {
            if (item.isPaused) continue
            var created = 0
            while (item.nextDue <= now && created < 400) {
                val due = item.nextDue
                made.add(
                    Expense(item.title, item.amount, due, item.budgetId, item.subcategoryId, item.note)
                        .also { it.recurringKey = item.occurrenceKey(due) },
                )
                item.generatedCount += 1
                created += 1
            }
        }
        return made
    }
}

// region Currency

object Currency {
    var override: String? = null
    var saved: String? = null
    val common = listOf("USD", "EUR", "GBP", "CAD", "AUD", "NZD", "JPY", "CNY", "INR", "MXN", "BRL", "CHF", "SEK", "NOK", "DKK", "SGD", "HKD", "KRW", "ZAR", "AED")

    val code: String
        get() = override ?: saved ?: runCatching { java.util.Currency.getInstance(Locale.getDefault()).currencyCode }.getOrNull() ?: "USD"

    fun name(code: String): String = runCatching { java.util.Currency.getInstance(code).displayName }.getOrDefault(code)

    fun format(value: Double, code: String = this.code, fractionDigits: Int? = null): String {
        val f = NumberFormat.getCurrencyInstance(Locale.getDefault())
        f.currency = java.util.Currency.getInstance(code)
        if (fractionDigits != null) { f.minimumFractionDigits = fractionDigits; f.maximumFractionDigits = fractionDigits }
        return f.format(value)
    }
}

val Double.money: String get() = Currency.format(this)

/** Money without cents when they're zero, for tight spaces. */
val Double.shortMoney: String
    get() = if (this == Math.floor(this) && Currency.format(this, fractionDigits = 0).isNotEmpty()) Currency.format(this, fractionDigits = 0) else money

// endregion
