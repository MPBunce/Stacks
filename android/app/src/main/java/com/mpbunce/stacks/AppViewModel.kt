package com.mpbunce.stacks

import android.app.Application
import android.content.Context
import android.content.Intent
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.content.FileProvider
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.mpbunce.stacks.core.Budget
import com.mpbunce.stacks.core.BudgetCategory
import com.mpbunce.stacks.core.BudgetTemplate
import com.mpbunce.stacks.core.Cal
import com.mpbunce.stacks.core.CsvExport
import com.mpbunce.stacks.core.CsvImport
import com.mpbunce.stacks.core.Currency
import com.mpbunce.stacks.core.Expense
import com.mpbunce.stacks.core.GameState
import com.mpbunce.stacks.core.IncomeStore
import com.mpbunce.stacks.core.KeyValueStore
import com.mpbunce.stacks.core.Ledger
import com.mpbunce.stacks.core.PayoffOrder
import com.mpbunce.stacks.core.RecurringEngine
import com.mpbunce.stacks.core.RecurringExpense
import com.mpbunce.stacks.core.Reward
import com.mpbunce.stacks.core.RewardCenter
import com.mpbunce.stacks.core.SaveGame
import com.mpbunce.stacks.core.SavingsGoal
import com.mpbunce.stacks.data.StacksDatabase
import com.mpbunce.stacks.core.Subcategory
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import java.io.File

enum class Tab(val title: String) { Today("Today"), Save("Save"), Budgets("Budgets"), Stats("Stats") }

/** Full-screen pages that sit above the tabs. */
sealed interface Overlay {
    data class AddEntry(val saving: Boolean = false, val goalId: Long? = null, val editId: Long? = null) : Overlay
    data class BudgetDetail(val budgetId: Long) : Overlay
    data class NewBudget(val unused: Int = 0) : Overlay
    object Activity : Overlay
    data class GoalEditor(val goalId: Long? = null, val debt: Boolean = false) : Overlay
    data class GoalDetail(val goalId: Long) : Overlay
    object Impulse : Overlay
    object Settings : Overlay
    object ImportCsv : Overlay
    object Collection : Overlay
}

/** Settings kept outside the database. */
data class Prefs(
    val income: Double = 0.0, val incomeLog: String = "", val currency: String? = null,
    val payoff: PayoffOrder = PayoffOrder.Snowball,
    /** Start of the month being viewed; 0 = the current month. */
    val viewMonthRaw: Long = 0,
)

class AppViewModel(app: Application) : AndroidViewModel(app) {
    private val db = StacksDatabase.get(app)
    private val sp = app.getSharedPreferences("stacks", Context.MODE_PRIVATE)

    private val store = object : KeyValueStore {
        override fun getInt(key: String) = sp.getInt(key, 0)
        override fun putInt(key: String, value: Int) { sp.edit().putInt(key, value).apply() }
        override fun getStrings(key: String): Set<String> = sp.getStringSet(key, emptySet()) ?: emptySet()
        override fun putStrings(key: String, value: Set<String>) { sp.edit().putStringSet(key, value.toSet()).apply() }
    }

    // region UI state

    var tab by mutableStateOf(Tab.Today)
    var overlays by mutableStateOf(listOf<Overlay>())
        private set
    var message by mutableStateOf<String?>(null)
    var reward by mutableStateOf<Reward?>(null)

    /** The last thing deleted, so it can be put back. */
    var undo by mutableStateOf<(() -> Unit)?>(null)
        private set

    fun open(o: Overlay) { overlays = overlays + o }
    fun back() { overlays = overlays.dropLast(1) }
    fun closeAll() { overlays = emptyList() }

    // endregion

    // region Data

    private val _prefs = MutableStateFlow(readPrefs())
    val prefs: StateFlow<Prefs> = _prefs

    private fun readPrefs() = Prefs(
        income = sp.getFloat("income", 0f).toDouble().let { sp.getString("incomeExact", null)?.toDoubleOrNull() ?: it },
        incomeLog = sp.getString("incomeLog", "") ?: "",
        currency = sp.getString("currency", null),
        payoff = PayoffOrder.fromRaw(sp.getString("payoff", null)),
        viewMonthRaw = sp.getLong("viewMonth", 0),
    ).also { Currency.saved = it.currency }

    private val tables: kotlinx.coroutines.flow.Flow<Ledger> = combine(
        db.budgets().observe(), db.expenses().observe(), db.goals().observe(),
        db.subcategories().observe(), db.recurring().observe(),
    ) { arr: Array<Any?> -> arr }
        .combine(_prefs) { a: Array<Any?>, p: Prefs ->
            @Suppress("UNCHECKED_CAST")
            Ledger(a[0] as List<Budget>, a[1] as List<Expense>, a[2] as List<SavingsGoal>, a[3] as List<Subcategory>,
                a[4] as List<RecurringExpense>, p.income, p.incomeLog)
        }

    val ledger: StateFlow<Ledger> = tables
        .stateIn(viewModelScope, SharingStarted.Eagerly, Ledger())

    /** The month the whole app is looking at. */
    val viewMonth: Long get() = _prefs.value.viewMonthRaw.let { if (it <= 0) Cal.currentMonth() else minOf(Cal.startOfMonth(it), Cal.currentMonth()) }

    fun shiftMonth(delta: Int) {
        val next = Cal.addMonths(viewMonth, delta)
        val raw = if (next >= Cal.currentMonth()) 0L else next
        sp.edit().putLong("viewMonth", raw).apply()
        _prefs.value = _prefs.value.copy(viewMonthRaw = raw)
    }

    fun jumpToCurrentMonth() {
        sp.edit().putLong("viewMonth", 0).apply()
        _prefs.value = _prefs.value.copy(viewMonthRaw = 0)
    }

    init {
        processRecurring()
    }

    /** Creates an expense for every repeating item that has come due. Safe to call repeatedly. */
    fun processRecurring() {
        viewModelScope.launch {
            val items = db.recurring().all()
            val seen = db.expenses().recurringKeys().toHashSet()
            val made = RecurringEngine.process(items).filter { it.recurringKey !in seen }
            if (made.isNotEmpty()) {
                db.expenses().insertAll(made)
                db.recurring().updateAll(items)
            }
        }
    }

    // endregion

    // region Settings

    fun setIncome(value: Double) {
        val p = _prefs.value
        val (income, log) = IncomeStore.set(value, p.income, p.incomeLog)
        sp.edit().putString("incomeExact", income.toString()).putString("incomeLog", log).apply()
        _prefs.value = p.copy(income = income, incomeLog = log)
    }

    fun setCurrency(code: String?) {
        sp.edit().putString("currency", code).apply()
        Currency.saved = code
        _prefs.value = _prefs.value.copy(currency = code)
    }

    fun setPayoff(order: PayoffOrder) {
        sp.edit().putString("payoff", order.raw).apply()
        _prefs.value = _prefs.value.copy(payoff = order)
    }

    /** First run: set income and create the three starter budgets. */
    fun start(income: Double) {
        setIncome(income)
        viewModelScope.launch { db.budgets().insertAll(BudgetTemplate.all[0].budgets(income)) }
    }

    // endregion

    // region Expenses

    fun addExpense(e: Expense) { viewModelScope.launch { db.expenses().insert(e) } }

    fun addRecurring(r: RecurringExpense) {
        viewModelScope.launch {
            db.recurring().insert(r)
            processRecurring()
        }
    }

    fun updateExpense(e: Expense) { viewModelScope.launch { db.expenses().update(e) } }

    fun deleteExpense(e: Expense) {
        viewModelScope.launch {
            db.expenses().delete(e)
            val copy = Expense(e.title, e.amount, e.date, e.budgetId, e.subcategoryId, e.note, e.goalId).also { it.recurringKey = e.recurringKey }
            offerUndo("Deleted ${e.title.ifEmpty { "entry" }}") { viewModelScope.launch { db.expenses().insert(copy) } }
        }
    }

    private fun offerUndo(text: String, action: () -> Unit) {
        message = text
        undo = action
    }

    fun runUndo() { undo?.invoke(); undo = null }
    fun clearUndo() { undo = null }

    /** Records a save and works out what it earned. */
    fun recordSave(amount: Double, goal: SavingsGoal?, note: String, date: Long) {
        if (amount <= 0) return
        viewModelScope.launch {
            val ledger = ledger.value
            val savings = ledger.budgets.firstOrNull { it.category.isSavings }
                ?: Budget(BudgetCategory.Savings.title, BudgetCategory.Savings, 0.0).also { it.id = db.budgets().insert(it) }
            val before = GameState.make(ledger)
            val finishes = goal != null && !ledger.isDone(goal) && ledger.saved(goal) + amount >= goal.target
            val event = Expense(goal?.name ?: "Savings", amount, date, savings.id, note = note, goalId = goal?.id)
            val after = GameState.make(
                Ledger(ledger.budgets, ledger.expenses + event, ledger.goals, ledger.subcategories, ledger.recurring, ledger.income, ledger.incomeLog),
            )
            db.expenses().insert(event)
            val award = RewardCenter.award(before, after, if (finishes) goal?.name else null, store)
            if (award != null) { reward = award; message = "+${award.xp} XP" }
        }
    }

    /** The savings budget, made on the spot if there isn't one yet. */
    suspend fun savingsBudgetId(): Long {
        ledger.value.budgets.firstOrNull { it.category.isSavings }?.let { return it.id }
        return db.budgets().insert(Budget(BudgetCategory.Savings.title, BudgetCategory.Savings, 0.0))
    }

    fun editSave(e: Expense, goalId: Long?, name: String) {
        viewModelScope.launch {
            e.budgetId = savingsBudgetId(); e.goalId = goalId; e.title = name; e.subcategoryId = null
            db.expenses().update(e)
        }
    }

    // endregion

    // region Budgets

    fun createBudget(name: String, category: BudgetCategory, limit: Double) {
        viewModelScope.launch { db.budgets().insert(Budget(name, category, limit)) }
    }

    fun applyTemplate(template: BudgetTemplate) {
        viewModelScope.launch {
            val income = _prefs.value.income
            template.budgets(income).forEach { new ->
                // Update a same-category budget instead of doubling up.
                val existing = ledger.value.budgets.firstOrNull { it.category == new.category }
                if (existing != null) { existing.setLimit(new.limit); db.budgets().update(existing) } else db.budgets().insert(new)
            }
        }
    }

    fun saveBudget(b: Budget) { viewModelScope.launch { db.budgets().update(b) } }

    fun deleteBudget(b: Budget) {
        viewModelScope.launch {
            val spent = db.expenses().forBudget(b.id)
            db.expenses().deleteAll(spent)
            db.subcategories().deleteForBudget(b.id)
            db.recurring().deleteForBudget(b.id)
            db.budgets().delete(b)
        }
    }

    fun addSubcategory(s: Subcategory) { viewModelScope.launch { db.subcategories().insert(s) } }

    fun deleteSubcategory(s: Subcategory) {
        viewModelScope.launch { db.expenses().detachSubcategory(s.id); db.subcategories().delete(s) }
    }

    fun saveRecurring(r: RecurringExpense) { viewModelScope.launch { db.recurring().update(r) } }
    fun deleteRecurring(r: RecurringExpense) { viewModelScope.launch { db.recurring().delete(r) } }

    // endregion

    // region Goals

    fun saveGoal(g: SavingsGoal) {
        viewModelScope.launch { if (g.id == 0L) g.id = db.goals().insert(g) else db.goals().update(g) }
    }

    fun deleteGoal(g: SavingsGoal) {
        viewModelScope.launch { db.expenses().detachGoal(g.id); db.goals().delete(g) }
    }

    // endregion

    // region CSV

    /** Imports spending rows. Rows with a known budget name go there; the rest go to [defaultBudgetId]. */
    fun importRows(rows: List<CsvImport.Row>, defaultBudgetId: Long): Int {
        val budgets = ledger.value.budgets
        val made = rows.map { r ->
            val target = budgets.firstOrNull { it.name.equals(r.budgetName, ignoreCase = true) }?.id ?: defaultBudgetId
            Expense(r.title, r.amount, r.date, target, note = r.note)
        }
        viewModelScope.launch { db.expenses().insertAll(made) }
        return made.size
    }

    fun exportCsv() {
        val context = getApplication<Application>()
        val text = CsvExport.csv(ledger.value)
        val dir = File(context.cacheDir, "exports").apply { mkdirs() }
        val file = File(dir, "stacks-expenses.csv").apply { writeText(text) }
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.files", file)
        val send = Intent(Intent.ACTION_SEND).apply {
            type = "text/csv"
            putExtra(Intent.EXTRA_STREAM, uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        context.startActivity(Intent.createChooser(send, "Export expenses").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    }

    // endregion

    /** The game as it stands now. */
    fun game(): SaveGame = GameState.make(ledger.value)
}
