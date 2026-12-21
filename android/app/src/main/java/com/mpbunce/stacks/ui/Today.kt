package com.mpbunce.stacks.ui

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ChevronLeft
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material3.Button
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.mpbunce.stacks.AppViewModel
import com.mpbunce.stacks.Overlay
import com.mpbunce.stacks.Tab
import com.mpbunce.stacks.core.Budget
import com.mpbunce.stacks.core.BudgetCategory
import com.mpbunce.stacks.core.Cal
import com.mpbunce.stacks.core.Expense
import com.mpbunce.stacks.core.GameState
import com.mpbunce.stacks.core.Ledger
import com.mpbunce.stacks.core.MonthSummary
import com.mpbunce.stacks.core.money
import com.mpbunce.stacks.core.shortMoney
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle
import java.util.Locale

fun monthTitle(ms: Long): String = DateTimeFormatter.ofPattern("MMMM yyyy", Locale.getDefault()).format(Cal.at(ms))
fun shortDate(ms: Long): String = DateTimeFormatter.ofPattern("MMM d", Locale.getDefault()).format(Cal.at(ms))
fun longDate(ms: Long): String = DateTimeFormatter.ofLocalizedDate(FormatStyle.MEDIUM).format(Cal.at(ms))

fun categoryColor(c: BudgetCategory): Color = when (c) {
    BudgetCategory.Expenses -> Palette.expenses
    BudgetCategory.Fun -> Palette.fun_
    BudgetCategory.Savings -> Palette.savings
}

@Composable
fun MonthSwitcher(vm: AppViewModel) {
    val month = vm.viewMonth
    val current = Cal.isCurrent(month)
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween) {
        IconButton(onClick = { vm.shiftMonth(-1) }) { Icon(Icons.Default.ChevronLeft, "Previous month") }
        Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.clickable { vm.jumpToCurrentMonth() }) {
            Text(monthTitle(month), fontWeight = FontWeight.Bold, fontSize = 18.sp)
            if (!current) Caption("Tap for this month")
        }
        IconButton(onClick = { vm.shiftMonth(1) }, enabled = !current) { Icon(Icons.Default.ChevronRight, "Next month") }
    }
}

@Composable
fun TodayScreen(vm: AppViewModel) {
    val ledger by vm.ledger.collectAsState()
    val prefs by vm.prefs.collectAsState()
    val month = vm.viewMonth
    val current = Cal.isCurrent(month)

    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(start = 16.dp, end = 16.dp, top = 16.dp, bottom = 96.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
        if (ledger.budgets.isEmpty()) {
            EmptyState(vm, prefs.income)
        } else {
        MonthSwitcher(vm)
        HeroCard(MonthSummary(ledger, month), month)
        if (current) {
            StreakStrip(vm, ledger)
            OutlinedButton(onClick = { vm.open(Overlay.Impulse) }, modifier = Modifier.fillMaxWidth()) { Text("Should I buy it?") }
        }
        Card {
            SectionLabel("Budgets")
            ledger.budgets.forEach { b -> BudgetRow(b, ledger, month) { vm.open(Overlay.BudgetDetail(b.id)) } }
        }
        val recent = ledger.expenses.filter { Cal.isInMonth(it.date, month) }.take(4)
        Card {
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                SectionLabel("Recent")
                if (recent.isNotEmpty()) Text("See all", color = MaterialTheme.colorScheme.primary, modifier = Modifier.clickable { vm.open(Overlay.Activity) })
            }
            if (recent.isEmpty()) Caption(if (current) "Nothing logged yet. Tap + to add spending." else "Nothing logged this month.")
            recent.forEach { e -> ExpenseLine(e, ledger) { vm.open(Overlay.AddEntry(editId = e.id)) } }
        }
        }
    }
}

@Composable
private fun EmptyState(vm: AppViewModel, income: Double) {
    var text by remember { mutableStateOf("") }
    Card {
        Text("Let's get stacking", fontSize = 24.sp, fontWeight = FontWeight.Bold)
        Text(
            if (income > 0) "Start with a simple plan. You can change it any time in Budgets."
            else "Enter your monthly take-home pay and Stacks splits it into bills, fun money and savings.",
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
        if (income <= 0) {
            MoneyField(text, { text = it }, "Monthly income", Modifier.fillMaxWidth())
            Caption("A rough number is fine. You can change it any time.")
        }
        val amount = if (income > 0) income else text.amount()
        Button(onClick = { vm.start(amount) }, enabled = amount > 0, modifier = Modifier.fillMaxWidth()) { Text("Start") }
    }
}

@Composable
fun HeroCard(s: MonthSummary, month: Long) {
    val over = s.isOver
    val color = if (over) Palette.bad else if (s.fraction > 0.8) Palette.warn else Palette.good
    Card(border = color) {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
            Column {
                Caption(if (over) "Over by" else "Left to spend")
                Text(Math.abs(s.remaining).money, fontSize = 34.sp, fontWeight = FontWeight.Bold, color = color)
            }
            Pill(if (over) "Over plan" else if (s.fraction > 0.8) "Close" else "On track", color)
        }
        Bar(s.fraction, color)
        KeyRow("Spent", s.spending.money)
        KeyRow("Plan", s.spendable.money)
        if (s.savingsGoal > 0 || s.saved > 0) KeyRow("Saved", "${s.saved.money} of ${s.savingsGoal.money}")
        if (Cal.isCurrent(month) && s.spendable > 0) {
            val pace = s.pace()
            Caption(if (pace >= 0) "${pace.money} ahead of an even pace" else "${(-pace).money} behind an even pace", color = if (pace >= 0) Palette.good else Palette.warn)
        }
    }
}

@Composable
private fun StreakStrip(vm: AppViewModel, ledger: Ledger) {
    val g = GameState.make(ledger)
    Card(border = if (g.savedThisWeek) Palette.good else null, onClick = { vm.tab = Tab.Save }) {
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween) {
            Column {
                Text(if (g.streak > 0) "🔥 ${g.streak}-week save streak" else "Start a save streak", fontWeight = FontWeight.SemiBold)
                Caption(if (g.savedThisWeek) "Saved this week" else "Save anything by the end of the week")
            }
            Column(horizontalAlignment = Alignment.End) {
                Text("Lv ${g.level}", fontWeight = FontWeight.Bold, color = MaterialTheme.colorScheme.primary)
                Caption(g.total.shortMoney)
            }
        }
    }
}

@Composable
fun BudgetRow(b: Budget, ledger: Ledger, month: Long, onClick: () -> Unit) {
    val limit = b.limitIn(month)
    val spent = ledger.spent(b, month)
    val frac = if (limit > 0) spent / limit else 0.0
    val color = if (b.category.isSavings) Palette.savings else if (frac > 1) Palette.bad else if (frac >= 0.8) Palette.warn else categoryColor(b.category)
    Column(Modifier.fillMaxWidth().clickable(onClick = onClick), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text(b.name, fontWeight = FontWeight.Medium)
            Text("${spent.shortMoney} / ${limit.shortMoney}", color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        Bar(frac, color)
    }
}

@Composable
fun ExpenseLine(e: Expense, ledger: Ledger, showDate: Boolean = true, onClick: () -> Unit) {
    val budget = ledger.budget(e.budgetId)
    val saves = budget?.category?.isSavings ?: ledger.goals.any { it.id == e.goalId }
    Row(Modifier.fillMaxWidth().clickable(onClick = onClick).padding(vertical = 4.dp), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f)) {
            Text(e.title.ifEmpty { budget?.name ?: "Expense" }, fontWeight = FontWeight.Medium, maxLines = 1)
            Caption(listOfNotNull(if (showDate) shortDate(e.date) else null, budget?.name).joinToString(" · "))
        }
        Text((if (saves) "+" else "−") + e.amount.money, fontWeight = FontWeight.SemiBold, color = if (saves) Palette.good else MaterialTheme.colorScheme.onSurface)
    }
}
