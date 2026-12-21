package com.mpbunce.stacks.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.mpbunce.stacks.AppViewModel
import com.mpbunce.stacks.Overlay
import com.mpbunce.stacks.core.ActivitySearch
import com.mpbunce.stacks.core.Budget
import com.mpbunce.stacks.core.Cal
import com.mpbunce.stacks.core.Expense
import com.mpbunce.stacks.core.GameState
import com.mpbunce.stacks.core.MonthSummary
import com.mpbunce.stacks.core.QuickAdd
import com.mpbunce.stacks.core.RecurringExpense
import com.mpbunce.stacks.core.RepeatFrequency
import com.mpbunce.stacks.core.SavingsGoal
import com.mpbunce.stacks.core.Subcategory
import com.mpbunce.stacks.core.money
import com.mpbunce.stacks.core.shortMoney

/** Log spending or a save; also edits an existing entry. */
@Composable
fun AddEntryScreen(vm: AppViewModel, o: Overlay.AddEntry) {
    val ledger by vm.ledger.collectAsState()
    val editing = o.editId?.let { id -> ledger.expenses.firstOrNull { it.id == id } }
    var saving by remember { mutableStateOf(o.saving) }
    var amountText by remember { mutableStateOf("") }
    var title by remember { mutableStateOf("") }
    var note by remember { mutableStateOf("") }
    var date by remember { mutableStateOf(Cal.now()) }
    var budgetId by remember { mutableStateOf<Long?>(null) }
    var subId by remember { mutableStateOf<Long?>(null) }
    var goalId by remember { mutableStateOf(o.goalId) }
    var repeat by remember { mutableStateOf<RepeatFrequency?>(null) }
    var loaded by remember { mutableStateOf(false) }

    LaunchedEffect(editing?.id, ledger.budgets.size) {
        if (loaded) return@LaunchedEffect
        if (o.editId != null && editing == null) return@LaunchedEffect
        if (editing != null) {
            saving = ledger.budget(editing.budgetId)?.category?.isSavings ?: false
            budgetId = editing.budgetId; subId = editing.subcategoryId; goalId = editing.goalId
            amountText = QuickAdd.text(editing.amount); title = editing.title; note = editing.note; date = editing.date
        } else {
            val month = vm.viewMonth
            date = if (Cal.isCurrent(month)) Cal.now() else Cal.addDays(month, minOf(Cal.dayOfMonth(Cal.now()), Cal.daysInMonth(month)) - 1)
            budgetId = ledger.budgets.firstOrNull { !it.category.isSavings }?.id
        }
        loaded = true
    }

    val spendBudgets = ledger.budgets.filter { !it.category.isSavings }
    val amount = amountText.amount()
    val canSave = amount > 0 && (saving || budgetId != null)
    val subs = ledger.subcategories.filter { it.budgetId == budgetId }

    Scaffold(
        topBar = {
            TopBar(if (editing != null) "Edit" else if (saving) "Save money" else "Log spending", vm::back) {
                if (editing != null) IconButton(onClick = { vm.deleteExpense(editing); vm.back() }) { Icon(Icons.Default.Delete, "Delete") }
            }
        },
        bottomBar = {
            Button(
                onClick = {
                    if (saving) {
                        val goal = ledger.goals.firstOrNull { it.id == goalId }
                        if (editing != null) { editing.amount = amount; editing.note = note.trim(); editing.date = date; vm.editSave(editing, goalId, goal?.name ?: "Savings") }
                        else vm.recordSave(amount, goal, note.trim(), date)
                    } else if (editing != null) {
                        editing.amount = amount; editing.title = title.trim(); editing.note = note.trim(); editing.date = date
                        editing.budgetId = budgetId; editing.subcategoryId = subId; editing.goalId = null
                        vm.updateExpense(editing)
                    } else if (repeat != null) {
                        vm.addRecurring(RecurringExpense(title.trim(), amount, repeat!!, date, budgetId, subId, note.trim()))
                    } else vm.addExpense(Expense(title.trim(), amount, date, budgetId, subId, note.trim()))
                    vm.back()
                },
                enabled = canSave,
                colors = if (saving) ButtonDefaults.buttonColors(containerColor = Palette.good) else ButtonDefaults.buttonColors(),
                modifier = Modifier.fillMaxWidth().padding(16.dp),
            ) { Text(if (saving) "Save it" else "Save") }
        },
    ) { pad ->
        Column(Modifier.fillMaxSize().padding(pad).verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
            if (editing == null) Chips(listOf(false, true), saving, { if (it) "Save" else "Spend" }, { saving = it })
            MoneyField(amountText, { amountText = it }, "Amount", Modifier.fillMaxWidth())
            if (saving) {
                SectionLabel("Toward")
                Chips(listOf<SavingsGoal?>(null) + ledger.goals.filter { !ledger.isDone(it) || it.id == goalId },
                    ledger.goals.firstOrNull { it.id == goalId }, { it?.name ?: "Just saving" }, { goalId = it?.id })
                if (editing == null) {
                    val game = GameState.make(ledger)
                    Card {
                        Text("+${game.xpFor(amount)} XP", fontWeight = FontWeight.Bold, fontSize = 18.sp)
                        Caption(
                            if (game.savedThisWeek) "Streak already safe this week"
                            else if (game.streak > 0) "Keeps your ${game.streak}-week streak alive" else "Starts a save streak",
                        )
                    }
                }
            } else {
                if (spendBudgets.isEmpty()) Caption("Create a budget first, then log spending here.")
                if (editing == null) {
                    val frequent = QuickAdd.frequent(ledger.expenses.filter { ledger.budget(it.budgetId)?.category?.isSavings == false })
                    if (frequent.isNotEmpty()) {
                        SectionLabel("Quick add")
                        Chips(frequent, null, { "${it.title} · ${it.amount.shortMoney}" }, {
                            amountText = QuickAdd.text(it.amount); title = it.title; budgetId = it.budgetId; subId = it.subcategoryId
                        })
                    }
                }
                SectionLabel("Budget")
                Chips(spendBudgets, spendBudgets.firstOrNull { it.id == budgetId }, { it.name }, { budgetId = it.id; subId = null })
                if (subs.isNotEmpty()) {
                    SectionLabel("Category")
                    Chips(listOf<Subcategory?>(null) + subs, subs.firstOrNull { it.id == subId }, { it?.name ?: "None" }, { subId = it?.id })
                }
                TextInput(title, {
                    title = it
                    QuickAdd.lastUse(it, ledger.expenses)?.let { m -> if (editing == null && ledger.budget(m.budgetId)?.category?.isSavings == false) { budgetId = m.budgetId; subId = m.subcategoryId } }
                }, "Name: rent, groceries, coffee…", Modifier.fillMaxWidth())
            }
            TextInput(note, { note = it }, "Note (optional)", Modifier.fillMaxWidth())
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween, modifier = Modifier.fillMaxWidth()) {
                Text("Date: ${longDate(date)}")
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedButton(onClick = { date = Cal.addDays(date, -1) }) { Text("−1 day") }
                    OutlinedButton(onClick = { if (Cal.startOfDay(date) < Cal.startOfDay(Cal.now())) date = Cal.addDays(date, 1) }) { Text("+1 day") }
                }
            }
            if (!saving && editing == null) {
                SectionLabel("Repeats")
                Chips(listOf<RepeatFrequency?>(null) + RepeatFrequency.values().toList(), repeat, { it?.title ?: "One time" }, { repeat = it })
                repeat?.let { Caption("Logged on the date above, then ${it.title.lowercase()}. Manage it in Budgets.") }
            }
        }
    }
}

@Composable
fun ActivityScreen(vm: AppViewModel) {
    val ledger by vm.ledger.collectAsState()
    var query by remember { mutableStateOf("") }
    var budget by remember { mutableStateOf<Budget?>(null) }
    var allTime by remember { mutableStateOf(false) }
    val month = vm.viewMonth
    val results = ActivitySearch.filter(ledger.expenses, ledger, query, budget, if (allTime) null else month)
    val days = results.groupBy { Cal.startOfDay(it.date) }.toSortedMap(compareByDescending { it })

    Scaffold(topBar = { TopBar("Activity", vm::back) }) { pad ->
        LazyColumn(Modifier.fillMaxSize().padding(pad), contentPadding = androidx.compose.foundation.layout.PaddingValues(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            item {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    TextInput(query, { query = it }, "Search name, note, budget or amount", Modifier.fillMaxWidth())
                    Chips(listOf<Budget?>(null) + ledger.budgets, budget, { it?.name ?: "All budgets" }, { budget = it })
                    Chips(listOf(false, true), allTime, { if (it) "All time" else monthTitle(month) }, { allTime = it })
                    Caption("${results.size} entries · ${results.sumOf { it.amount }.money}")
                }
            }
            days.forEach { (day, items) ->
                item { SectionLabel(longDate(day), Modifier.padding(top = 8.dp)) }
                item {
                    Card { items.forEach { e -> ExpenseLine(e, ledger, showDate = false) { vm.open(Overlay.AddEntry(editId = e.id)) } } }
                }
            }
            if (results.isEmpty()) item { Caption("Nothing matches.") }
        }
    }
}

/** "Should I buy it?": type a price, see what it costs your plan and goals, then buy it or skip it and save it. */
@Composable
fun ImpulseScreen(vm: AppViewModel) {
    val ledger by vm.ledger.collectAsState()
    var priceText by remember { mutableStateOf("") }
    val price = priceText.amount()
    val month = Cal.currentMonth()
    val summary = MonthSummary(ledger, month)
    val daysLeft = maxOf(Cal.daysInMonth(month) - Cal.dayOfMonth(Cal.now()) + 1, 1)
    val perDay = maxOf(summary.remaining, 0.0) / daysLeft
    val fun_ = ledger.budgets.firstOrNull { it.category == com.mpbunce.stacks.core.BudgetCategory.Fun }
    val goal = ledger.goals.filter { !it.isDebt && !ledger.isDone(it) }.maxByOrNull { ledger.progress(it) }
    val weeklyPace = GameState.saves(ledger).filter { it.date >= Cal.addDays(Cal.now(), -56) }.sumOf { it.amount } / 8

    Scaffold(topBar = { TopBar("Should I buy it?", vm::back) }) { pad ->
        Column(Modifier.fillMaxSize().padding(pad).verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
            MoneyField(priceText, { priceText = it }, "Price", Modifier.fillMaxWidth())
            if (price > 0) {
                val funLeft = fun_?.let { it.limit - ledger.spent(it, month) }
                val (word, color, advice) = when {
                    price > summary.remaining -> Triple("Over plan", Palette.bad, "This would put you over your plan for the month.")
                    funLeft != null && price > funLeft -> Triple("Close", Palette.warn, "You can afford it, but it eats into the rest of the month.")
                    price <= perDay -> Triple("Easy", Palette.good, "Fits inside today's budget.")
                    else -> Triple("Close", Palette.warn, "You can afford it, but it eats into the rest of the month.")
                }
                Card(border = color) {
                    Pill(word, color)
                    Text(advice)
                    KeyRow("Left this month", "${summary.remaining.money} → ${(summary.remaining - price).money}")
                    if (perDay > 0) KeyRow("Days of spending", String.format("%.1f days", price / perDay))
                    if (funLeft != null) KeyRow("Fun money left", (funLeft - price).money)
                    if (goal != null) {
                        if (weeklyPace > 0) KeyRow("Delays ${goal.name}", String.format("≈ %.1f days", price / (weeklyPace / 7)))
                        else KeyRow("Of ${goal.name}", "${Math.round(price / maxOf(goal.target, 1.0) * 100)}%")
                    }
                }
                Button(
                    onClick = {
                        vm.recordSave(price, goal, "${GameState.SKIP_NOTE} ${price.money}", Cal.now())
                        vm.back()
                    },
                    colors = ButtonDefaults.buttonColors(containerColor = Palette.good), modifier = Modifier.fillMaxWidth(),
                ) { Text("Skip it and save ${price.money}") }
                Caption("Skipping logs a save${goal?.let { " toward ${it.name}" } ?: ""}, earns XP and counts toward the Willpower badge.")
                OutlinedButton(onClick = vm::back, modifier = Modifier.fillMaxWidth()) { Text("I'll think about it") }
            }
        }
    }
}
