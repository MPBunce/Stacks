package com.mpbunce.stacks.core

import kotlin.math.max

/**
 * A value that changes over time, month by month: budget limits and monthly income.
 * Past months keep the value they had. Stored as text like `"000000:400.0;202603:300.0"`:
 * each entry is the month (yyyyMM) a value took effect; `000000` means "every month before the first change".
 */
class PlanHistory(text: String) {
    var entries: MutableList<Pair<Int, Double>> = text.split(";").mapNotNull { part ->
        val bits = part.split(":")
        if (bits.size != 2) return@mapNotNull null
        val m = bits[0].toIntOrNull() ?: return@mapNotNull null
        val v = bits[1].toDoubleOrNull() ?: return@mapNotNull null
        m to v
    }.sortedBy { it.first }.toMutableList()
        private set

    val text: String get() = entries.joinToString(";") { String.format("%06d:%s", it.first, it.second) }

    /** The value in effect during [month], or [current] if nothing was ever recorded. */
    fun value(month: Long, current: Double): Double {
        val k = Cal.monthKey(month)
        return entries.lastOrNull { it.first <= k }?.second ?: current
    }

    /** Records a change from [old] to [new], taking effect from the month of [now]. */
    fun change(old: Double, new: Double, now: Long = Cal.now()) {
        if (old == new) return
        val k = Cal.monthKey(now)
        if (entries.isEmpty()) entries = mutableListOf(0 to old)
        entries.removeAll { it.first == k }
        entries.add(k to new)
        entries.sortBy { it.first }
    }
}

/** Monthly take-home pay history. [log] is the stored [PlanHistory] text. */
object IncomeStore {
    fun income(month: Long, current: Double, log: String): Double = PlanHistory(log).value(month, current)

    /** The new (income, log) after changing income from this month on. */
    fun set(newIncome: Double, oldIncome: Double, log: String, now: Long = Cal.now()): Pair<Double, String> {
        val h = PlanHistory(log)
        h.change(oldIncome, newIncome, now)
        return newIncome to h.text
    }
}

/** Everything in the store, with the lookups the rules need. */
class Ledger(
    val budgets: List<Budget> = emptyList(),
    val expenses: List<Expense> = emptyList(),
    val goals: List<SavingsGoal> = emptyList(),
    val subcategories: List<Subcategory> = emptyList(),
    val recurring: List<RecurringExpense> = emptyList(),
    val income: Double = 0.0,
    val incomeLog: String = "",
) {
    private val budgetById = budgets.associateBy { it.id }
    private val subById = subcategories.associateBy { it.id }
    private val byBudget = expenses.groupBy { it.budgetId }
    private val byGoal = expenses.groupBy { it.goalId }

    fun budget(id: Long?): Budget? = id?.let { budgetById[it] }
    fun subcategory(id: Long?): Subcategory? = id?.let { subById[it] }
    fun expenses(of: Budget): List<Expense> = byBudget[of.id] ?: emptyList()
    fun spent(b: Budget, month: Long): Double = expenses(b).filter { Cal.isInMonth(it.date, month) }.sumOf { it.amount }
    fun spent(s: Subcategory, month: Long): Double =
        expenses.filter { it.subcategoryId == s.id && Cal.isInMonth(it.date, month) }.sumOf { it.amount }
    fun fractionSpent(b: Budget, month: Long): Double {
        val cap = b.limitIn(month)
        return if (cap > 0) spent(b, month) / cap else 0.0
    }
    fun saved(g: SavingsGoal): Double = (byGoal[g.id] ?: emptyList()).sumOf { it.amount }
    fun saves(g: SavingsGoal): List<Expense> = (byGoal[g.id] ?: emptyList()).sortedByDescending { it.date }
    fun progress(g: SavingsGoal): Double = if (g.target > 0) saved(g) / g.target else 0.0
    fun isDone(g: SavingsGoal): Boolean = g.target > 0 && saved(g) >= g.target
    fun remaining(g: SavingsGoal): Double = max(g.target - saved(g), 0.0)
    fun monthlyInterest(g: SavingsGoal): Double = if (g.isDebt && g.apr > 0) remaining(g) * g.apr / 100 / 12 else 0.0

    /** What to put away each week to finish by the deadline. */
    fun weeklyNeeded(g: SavingsGoal, now: Long = Cal.now()): Double? {
        val deadline = g.deadline ?: return null
        if (isDone(g)) return null
        val weeks = max((deadline - now).toDouble() / (7 * 86_400_000.0), 1.0)
        return remaining(g) / weeks
    }

    /** When the goal finishes at the average weekly pace since it was created (null until there's a save). */
    fun projectedFinish(g: SavingsGoal, now: Long = Cal.now()): Long? {
        val s = saved(g)
        if (isDone(g) || s <= 0) return null
        val weeks = max((now - g.createdAt).toDouble() / (7 * 86_400_000.0), 1.0)
        val perWeek = s / weeks
        return now + (remaining(g) / perWeek * 7 * 86_400_000.0).toLong()
    }
}

/** A split of monthly income across the three buckets, as whole percentages (sums to 100). */
class BudgetTemplate(val name: String, val blurb: String, val items: List<Pair<BudgetCategory, Int>>) {
    fun limit(percent: Int, income: Double): Double = Math.rint(income * percent / 100)

    fun budgets(income: Double): List<Budget> = items.map { (c, p) -> Budget(c.title, c, limit(p, income)) }

    companion object {
        val all = listOf(
            BudgetTemplate("Starter Quest", "The classic 50/30/20 split.", listOf(BudgetCategory.Expenses to 50, BudgetCategory.Fun to 30, BudgetCategory.Savings to 20)),
            BudgetTemplate("Student Mode", "Tight budget, max XP.", listOf(BudgetCategory.Expenses to 65, BudgetCategory.Fun to 20, BudgetCategory.Savings to 15)),
            BudgetTemplate("Hardcore Saver", "Big savings goal. No mercy.", listOf(BudgetCategory.Expenses to 50, BudgetCategory.Fun to 10, BudgetCategory.Savings to 40)),
        )
    }
}

/**
 * One month's numbers the way the tower sees them: money put into Savings budgets counts as saved,
 * not spent, and the tower is measured against what's left to spend after the savings goal.
 */
class MonthSummary(val ledger: Ledger, val month: Long) {
    val spending: Double
    val saved: Double
    val savingsGoal: Double

    /** Income minus the savings goal, or the non-savings limits added up when no income is set. */
    val spendable: Double

    init {
        val spend = ledger.budgets.filter { !it.category.isSavings }
        val save = ledger.budgets.filter { it.category.isSavings }
        spending = spend.sumOf { ledger.spent(it, month) }
        saved = save.sumOf { ledger.spent(it, month) }
        val plan = plan(ledger, month)
        savingsGoal = plan.first
        spendable = plan.second
    }

    val remaining: Double get() = spendable - spending
    val fraction: Double get() = if (spendable > 0) spending / spendable else 0.0
    val isOver: Boolean get() = spendable > 0 && spending > spendable
    val hasActivity: Boolean get() = spending > 0 || saved > 0

    /** Ahead of (+) or behind (−) an even spread of the plan through the month, as of [date]. */
    fun pace(date: Long = Cal.now()): Double =
        spendable * Cal.dayOfMonth(date) / Cal.daysInMonth(date) - spending

    companion object {
        /** The plan as it stood in [month]: that month's limits and income, not today's. Returns (savings goal, spendable). */
        fun plan(ledger: Ledger, month: Long): Pair<Double, Double> {
            val pay = IncomeStore.income(month, ledger.income, ledger.incomeLog)
            var goal = 0.0
            var limits = 0.0
            for (b in ledger.budgets) {
                if (b.category.isSavings) goal += b.limitIn(month) else limits += b.limitIn(month)
            }
            return goal to (if (pay > 0) max(pay - goal, 0.0) else limits)
        }

        /** Months in a row, ending the month before [month], that had spending and stayed within plan. */
        fun streak(ledger: Ledger, before: Long): Int {
            var count = 0
            for (back in 1..24) {
                val s = MonthSummary(ledger, Cal.addMonths(before, -back))
                if (!s.hasActivity || s.isOver) break
                count++
            }
            return count
        }
    }
}

/** Works out the savings game from the store. */
object GameState {
    /** Notes on saves made by skipping a buy in the "Should I buy it?" check start with this. */
    const val SKIP_NOTE = "Skipped:"

    /** Every expense in a Savings budget counts as a save. */
    fun saves(ledger: Ledger): List<SaveEvent> =
        ledger.budgets.filter { it.category.isSavings }.flatMap { b ->
            ledger.expenses(b).map { SaveEvent(it.date, it.amount, it.note.startsWith(SKIP_NOTE)) }
        }

    /**
     * Finished months (up to two years back) that had activity and stayed within that month's plan.
     * Each month is checked against its own limits and income, so editing a budget today can't take back a good month.
     */
    fun monthsOnPlan(ledger: Ledger, now: Long = Cal.now()): Int {
        val thisMonth = Cal.currentMonth()
        val earliest = Cal.addMonths(thisMonth, -24)
        val spent = HashMap<Long, Double>()
        val saved = HashMap<Long, Double>()
        for (b in ledger.budgets) {
            for (e in ledger.expenses(b)) {
                if (e.date < earliest || e.date >= thisMonth) continue
                val m = Cal.startOfMonth(e.date)
                if (b.category.isSavings) saved[m] = (saved[m] ?: 0.0) + e.amount else spent[m] = (spent[m] ?: 0.0) + e.amount
            }
        }
        return (spent.keys + saved.keys).toSet().count { m ->
            val spending = spent[m] ?: 0.0
            val active = spending > 0 || (saved[m] ?: 0.0) > 0
            val spendable = MonthSummary.plan(ledger, m).second
            active && !(spendable > 0 && spending > spendable)
        }
    }

    fun make(ledger: Ledger, now: Long = Cal.now()): SaveGame = SaveGame(
        saves = saves(ledger), monthsOnPlan = monthsOnPlan(ledger, now), goalsSet = ledger.goals.size,
        goalsDone = ledger.goals.count { ledger.isDone(it) }, currency = Currency.code, now = now,
    )
}

/** Which debt to throw extra money at first. */
enum class PayoffOrder(val raw: String, val title: String, val blurb: String) {
    Snowball("snowball", "Smallest first", "Clear small debts fast for quick wins."),
    Avalanche("avalanche", "Highest interest first", "Pay the least interest overall.");

    /** Unfinished debts in the order to pay them off. */
    fun sorted(debts: List<SavingsGoal>, ledger: Ledger): List<SavingsGoal> =
        debts.filter { it.isDebt && !ledger.isDone(it) }.sortedWith { a, b ->
            when (this) {
                Snowball -> if (ledger.remaining(a) == ledger.remaining(b)) b.apr.compareTo(a.apr) else ledger.remaining(a).compareTo(ledger.remaining(b))
                Avalanche -> if (a.apr == b.apr) ledger.remaining(a).compareTo(ledger.remaining(b)) else b.apr.compareTo(a.apr)
            }
        }

    companion object {
        fun fromRaw(raw: String?) = values().firstOrNull { it.raw == raw } ?: Snowball
    }
}

/** Picks the expenses worth one-tap re-logging, and remembers which budget a name goes in. */
object QuickAdd {
    /**
     * Up to four named expenses you log most, from the last 90 days. Each is the latest of its kind
     * (same name, case-insensitive, and budget), most-used first.
     */
    fun frequent(history: List<Expense>, now: Long = Cal.now(), limit: Int = 4): List<Expense> {
        val cutoff = Cal.addDays(now, -90)
        val counts = LinkedHashMap<String, Pair<Int, Expense>>()
        for (e in history) {
            if (e.date < cutoff || e.budgetId == null) continue
            val name = e.title.trim().lowercase()
            if (name.isEmpty()) continue
            val key = "$name|${e.budgetId}"
            val found = counts[key]
            counts[key] = if (found != null) found.first + 1 to (if (e.date > found.second.date) e else found.second) else 1 to e
        }
        return counts.values
            .sortedWith { a, b -> if (a.first != b.first) b.first.compareTo(a.first) else b.second.date.compareTo(a.second.date) }
            .take(limit).map { it.second }
    }

    /** The most recent expense with this name, ignoring case and spaces at the ends. */
    fun lastUse(name: String, history: List<Expense>): Expense? {
        val key = name.trim().lowercase()
        if (key.isEmpty()) return null
        return history.filter { it.title.trim().lowercase() == key }.maxByOrNull { it.date }
    }

    /** "5" for 5.00, "18.50" otherwise. */
    fun text(amount: Double): String {
        val s = String.format(java.util.Locale.US, "%.2f", amount)
        return if (s.endsWith(".00")) s.dropLast(3) else s
    }

    /** Keeps digits and a single decimal point (a typed comma counts as the point). */
    fun numbersOnly(s: String): String {
        val out = StringBuilder()
        var seenPoint = false
        for (ch in s) {
            if (ch in '0'..'9') out.append(ch)
            else if ((ch == '.' || ch == ',') && !seenPoint) { out.append('.'); seenPoint = true }
        }
        return out.toString()
    }
}

object ActivitySearch {
    fun matches(e: Expense, ledger: Ledger, query: String): Boolean {
        val words = query.lowercase().split(Regex("\\s+")).filter { it.isNotEmpty() }
        if (words.isEmpty()) return true
        val haystack = listOf(
            e.title, e.note, ledger.budget(e.budgetId)?.name ?: "", ledger.subcategory(e.subcategoryId)?.name ?: "",
            String.format(java.util.Locale.US, "%.2f", e.amount), e.amount.money,
        ).joinToString(" ").lowercase()
        return words.all { haystack.contains(it) }
    }

    fun filter(all: List<Expense>, ledger: Ledger, query: String, budget: Budget?, month: Long?): List<Expense> =
        all.filter { e ->
            (budget == null || e.budgetId == budget.id) &&
                (month == null || Cal.isInMonth(e.date, month)) && matches(e, ledger, query)
        }
}
