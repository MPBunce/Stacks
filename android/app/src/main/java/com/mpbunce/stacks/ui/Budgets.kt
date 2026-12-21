package com.mpbunce.stacks.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.mpbunce.stacks.AppViewModel
import com.mpbunce.stacks.Overlay
import com.mpbunce.stacks.core.BudgetCategory
import com.mpbunce.stacks.core.BudgetTemplate
import com.mpbunce.stacks.core.Cal
import com.mpbunce.stacks.core.MonthSummary
import com.mpbunce.stacks.core.QuickAdd
import com.mpbunce.stacks.core.Subcategory
import com.mpbunce.stacks.core.money
import com.mpbunce.stacks.core.shortMoney

@Composable
fun BudgetsScreen(vm: AppViewModel) {
    val ledger by vm.ledger.collectAsState()
    val prefs by vm.prefs.collectAsState()
    val month = vm.viewMonth
    var incomeText by remember(prefs.income) { mutableStateOf(if (prefs.income > 0) QuickAdd.text(prefs.income) else "") }
    val summary = MonthSummary(ledger, month)

    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(start = 16.dp, end = 16.dp, top = 16.dp, bottom = 96.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
        MonthSwitcher(vm)
        Card {
            SectionLabel("Monthly income")
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                MoneyField(incomeText, { incomeText = it }, "Take-home pay", Modifier.weight(1f))
                Button(onClick = { vm.setIncome(incomeText.amount()); vm.message = "Income updated from this month on" }, enabled = incomeText.amount() != prefs.income) { Text("Save") }
            }
            Caption("Changes apply from this month on. Earlier months keep their numbers.")
            KeyRow("Savings goal", summary.savingsGoal.money)
            KeyRow("Left to spend", summary.spendable.money)
        }
        Card {
            SectionLabel("Budgets")
            if (ledger.budgets.isEmpty()) Caption("No budgets yet.")
            ledger.budgets.forEach { b -> BudgetRow(b, ledger, month) { vm.open(Overlay.BudgetDetail(b.id)) } }
            OutlinedButton(onClick = { vm.open(Overlay.NewBudget()) }, modifier = Modifier.fillMaxWidth()) { Text("New budget") }
        }
        if (prefs.income > 0) Card {
            SectionLabel("Quick plans")
            BudgetTemplate.all.forEach { t ->
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween) {
                    Column(Modifier.weight(1f)) {
                        Text(t.name, fontWeight = FontWeight.Medium)
                        Caption("${t.blurb} ${t.items.joinToString("/") { it.second.toString() }}")
                    }
                    TextButton(onClick = { vm.applyTemplate(t); vm.message = "Applied ${t.name}" }) { Text("Use") }
                }
            }
        }
        val recurring = ledger.recurring
        if (recurring.isNotEmpty()) Card {
            SectionLabel("Repeating")
            recurring.forEach { r ->
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween) {
                    Column(Modifier.weight(1f)) {
                        Text(r.title.ifEmpty { "Repeating" }, fontWeight = FontWeight.Medium)
                        Caption("${r.amount.money} · ${r.frequency.title} · next ${shortDate(r.nextDue)}")
                    }
                    Switch(checked = !r.isPaused, onCheckedChange = { on -> r.setPaused(!on); vm.saveRecurring(r) })
                    IconButton(onClick = { vm.deleteRecurring(r) }) { Icon(Icons.Default.Delete, "Delete") }
                }
            }
        }
    }
}

@Composable
fun NewBudgetScreen(vm: AppViewModel) {
    var name by remember { mutableStateOf("") }
    var category by remember { mutableStateOf(BudgetCategory.Expenses) }
    var limit by remember { mutableStateOf("") }
    Scaffold(topBar = { TopBar("New budget", vm::back) }) { pad ->
        Column(Modifier.padding(pad).padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            TextInput(name, { name = it }, "Name", Modifier.fillMaxWidth())
            Chips(BudgetCategory.values().toList(), category, { it.title }, { category = it })
            MoneyField(limit, { limit = it }, "Monthly limit", Modifier.fillMaxWidth())
            Button(
                onClick = { vm.createBudget(name.trim(), category, limit.amount()); vm.back() },
                enabled = name.isNotBlank() && limit.amount() > 0, modifier = Modifier.fillMaxWidth(),
            ) { Text("Create") }
        }
    }
}

@Composable
fun BudgetDetailScreen(vm: AppViewModel, o: Overlay.BudgetDetail) {
    val ledger by vm.ledger.collectAsState()
    val budget = ledger.budgets.firstOrNull { it.id == o.budgetId }
    if (budget == null) { vm.back(); return }
    val month = vm.viewMonth
    var limitText by remember(budget.limit) { mutableStateOf(QuickAdd.text(budget.limit)) }
    var subName by remember { mutableStateOf("") }
    var confirmDelete by remember { mutableStateOf(false) }
    val subs = ledger.subcategories.filter { it.budgetId == budget.id }
    val spent = ledger.spent(budget, month)
    val limit = budget.limitIn(month)
    val expenses = ledger.expenses(budget).filter { Cal.isInMonth(it.date, month) }

    Scaffold(topBar = {
        TopBar(budget.name, vm::back) { IconButton(onClick = { confirmDelete = true }) { Icon(Icons.Default.Delete, "Delete budget") } }
    }) { pad ->
        Column(Modifier.fillMaxSize().padding(pad).verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
            Card {
                Text(monthTitle(month), fontWeight = FontWeight.SemiBold)
                Text(spent.money, fontSize = 30.sp, fontWeight = FontWeight.Bold)
                Caption("of ${limit.money}")
                Bar(if (limit > 0) spent / limit else 0.0, categoryColor(budget.category))
                if (limit > 0) Caption(if (spent > limit) "${(spent - limit).money} over" else "${(limit - spent).money} left")
            }
            Card {
                SectionLabel("Monthly limit")
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                    MoneyField(limitText, { limitText = it }, "Limit", Modifier.weight(1f))
                    Button(onClick = { budget.setLimit(limitText.amount()); vm.saveBudget(budget); vm.message = "Limit updated from this month on" }, enabled = limitText.amount() != budget.limit) { Text("Save") }
                }
                Caption("Earlier months keep the limit they had.")
            }
            Card {
                SectionLabel("Categories")
                subs.forEach { s ->
                    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween) {
                        Column { Text(s.name, fontWeight = FontWeight.Medium); Caption("${ledger.spent(s, month).shortMoney} this month") }
                        IconButton(onClick = { vm.deleteSubcategory(s) }) { Icon(Icons.Default.Delete, "Delete") }
                    }
                }
                Chips(Subcategory.suggestions(budget.category).filter { n -> subs.none { it.name == n } }, null, { it }, { vm.addSubcategory(Subcategory(it, 0.0, budget.id)) })
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                    TextInput(subName, { subName = it }, "New category", Modifier.weight(1f))
                    OutlinedButton(onClick = { vm.addSubcategory(Subcategory(subName.trim(), 0.0, budget.id)); subName = "" }, enabled = subName.isNotBlank()) { Text("Add") }
                }
            }
            Card {
                SectionLabel("This month")
                if (expenses.isEmpty()) Caption("Nothing logged.")
                expenses.forEach { e -> ExpenseLine(e, ledger) { vm.open(Overlay.AddEntry(editId = e.id)) } }
            }
        }
    }
    if (confirmDelete) AlertDialog(
        onDismissRequest = { confirmDelete = false },
        title = { Text("Delete ${budget.name}?") },
        text = { Text("This also deletes its ${ledger.expenses(budget).size} entries and repeating items. This can't be undone.") },
        confirmButton = { TextButton(onClick = { confirmDelete = false; vm.deleteBudget(budget); vm.back() }) { Text("Delete", color = MaterialTheme.colorScheme.error) } },
        dismissButton = { TextButton(onClick = { confirmDelete = false }) { Text("Cancel") } },
    )
}
