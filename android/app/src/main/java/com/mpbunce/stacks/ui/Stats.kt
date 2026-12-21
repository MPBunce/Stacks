package com.mpbunce.stacks.ui

import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.mpbunce.stacks.AppViewModel
import com.mpbunce.stacks.Overlay
import com.mpbunce.stacks.core.Cal
import com.mpbunce.stacks.core.CsvImport
import com.mpbunce.stacks.core.Currency
import com.mpbunce.stacks.core.MonthSummary
import com.mpbunce.stacks.core.QuickAdd
import com.mpbunce.stacks.core.money
import com.mpbunce.stacks.core.shortMoney

@Composable
fun StatsScreen(vm: AppViewModel) {
    val ledger by vm.ledger.collectAsState()
    val month = vm.viewMonth
    val summary = MonthSummary(ledger, month)
    val spendBudgets = ledger.budgets.filter { !it.category.isSavings }
    val months = (5 downTo 0).map { Cal.addMonths(Cal.currentMonth(), -it) }
    val totals = months.map { MonthSummary(ledger, it) }
    val peak = maxOf(totals.maxOfOrNull { maxOf(it.spending, it.spendable) } ?: 0.0, 1.0)
    val spentTotal = spendBudgets.sumOf { ledger.spent(it, month) }

    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(start = 16.dp, end = 16.dp, top = 16.dp, bottom = 96.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
        MonthSwitcher(vm)
        Card {
            SectionLabel("Where it went")
            if (spentTotal <= 0) Caption("No spending this month.")
            spendBudgets.forEach { b ->
                val s = ledger.spent(b, month)
                if (s > 0) {
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                        Text(b.name); Text("${s.money} · ${Math.round(s / spentTotal * 100)}%", color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                    Bar(s / spentTotal, categoryColor(b.category))
                    ledger.subcategories.filter { it.budgetId == b.id }.forEach { sub ->
                        val v = ledger.spent(sub, month)
                        if (v > 0) Caption("   ${sub.name}: ${v.money}")
                    }
                }
            }
        }
        Card {
            SectionLabel("Last 6 months")
            Row(Modifier.fillMaxWidth().height(140.dp), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.Bottom) {
                totals.forEachIndexed { i, t ->
                    Column(Modifier.weight(1f).fillMaxHeight(), verticalArrangement = Arrangement.Bottom, horizontalAlignment = Alignment.CenterHorizontally) {
                        val over = t.isOver
                        Box(
                            Modifier.fillMaxWidth().height((110 * (t.spending / peak)).dp.coerceAtLeast(2.dp))
                                .background(if (over) Palette.bad else MaterialTheme.colorScheme.primary, androidx.compose.foundation.shape.RoundedCornerShape(6.dp)),
                        )
                        Caption(java.time.format.DateTimeFormatter.ofPattern("MMM").format(Cal.at(months[i])))
                    }
                }
            }
            Caption("Red months went over plan.")
        }
        Card {
            SectionLabel(monthTitle(month))
            KeyRow("Spent", summary.spending.money)
            KeyRow("Plan", summary.spendable.money)
            KeyRow("Saved", summary.saved.money)
            KeyRow("Months in a row on plan", MonthSummary.streak(ledger, month).toString())
        }
    }
}

@Composable
fun SettingsScreen(vm: AppViewModel) {
    val prefs by vm.prefs.collectAsState()
    var incomeText by remember(prefs.income) { mutableStateOf(if (prefs.income > 0) QuickAdd.text(prefs.income) else "") }
    Scaffold(topBar = { TopBar("Settings", vm::back) }) { pad ->
        Column(Modifier.fillMaxSize().padding(pad).verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
            Card {
                SectionLabel("Currency")
                Chips(listOf<String?>(null) + Currency.common, prefs.currency, { it?.let { c -> c } ?: "Auto (${Currency.code})" }, { vm.setCurrency(it) })
                Caption("Level and badge goals scale with the currency, so ¥ and ₩ savers progress at the same pace as $.")
            }
            Card {
                SectionLabel("Monthly income")
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                    MoneyField(incomeText, { incomeText = it }, "Take-home pay", Modifier.weight(1f))
                    Button(onClick = { vm.setIncome(incomeText.amount()) }, enabled = incomeText.amount() != prefs.income) { Text("Save") }
                }
            }
            Card {
                SectionLabel("Your data")
                OutlinedButton(onClick = vm::exportCsv, modifier = Modifier.fillMaxWidth()) { Text("Export expenses (CSV)") }
                OutlinedButton(onClick = { vm.open(Overlay.ImportCsv) }, modifier = Modifier.fillMaxWidth()) { Text("Import from a bank CSV") }
                Caption("Everything stays on this device.")
            }
        }
    }
}

@Composable
fun ImportScreen(vm: AppViewModel) {
    val ledger by vm.ledger.collectAsState()
    val context = LocalContext.current
    var result by remember { mutableStateOf<CsvImport.Result?>(null) }
    var error by remember { mutableStateOf<String?>(null) }
    var budgetId by remember { mutableStateOf<Long?>(null) }
    val spendBudgets = ledger.budgets.filter { !it.category.isSavings }
    val target = budgetId ?: spendBudgets.firstOrNull()?.id

    val picker = rememberLauncherForActivityResult(ActivityResultContracts.GetContent()) { uri: Uri? ->
        if (uri == null) return@rememberLauncherForActivityResult
        error = null; result = null
        try {
            val text = context.contentResolver.openInputStream(uri)!!.bufferedReader().use { it.readText() }
            result = CsvImport.parse(text.removePrefix("﻿"))
        } catch (e: CsvImport.ImportException) {
            error = when (e.failure) {
                CsvImport.Failure.Empty -> "That file has no rows."
                CsvImport.Failure.NoDateColumn -> "Couldn't find a date column."
                CsvImport.Failure.NoAmountColumn -> "Couldn't find an amount column."
            }
        } catch (e: Exception) {
            error = "Couldn't read that file."
        }
    }

    Scaffold(topBar = { TopBar("Import CSV", vm::back) }) { pad ->
        Column(Modifier.fillMaxSize().padding(pad).verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
            Caption("Pick a CSV exported from your bank, or from Stacks. Only money out is imported.")
            Button(onClick = { picker.launch("*/*") }, modifier = Modifier.fillMaxWidth()) { Text("Choose file") }
            error?.let { Text(it, color = Palette.bad) }
            result?.let { r ->
                Card {
                    Text("${r.spending.size} spending rows", fontWeight = FontWeight.Bold, fontSize = 18.sp)
                    if (r.skipped > 0) Caption("${r.skipped} rows skipped (no readable date or amount).")
                    Caption("Total ${r.spending.sumOf { it.amount }.money}")
                    r.spending.take(5).forEach { KeyRow("${shortDate(it.date)} ${it.title}".take(34), it.amount.money) }
                    if (!r.hasBudgetColumn) {
                        SectionLabel("Put them in")
                        Chips(spendBudgets, spendBudgets.firstOrNull { it.id == target }, { it.name }, { budgetId = it.id })
                    }
                    Button(
                        onClick = { val n = vm.importRows(r.spending, target ?: 0); vm.message = "Imported $n entries"; vm.back() },
                        enabled = r.spending.isNotEmpty() && target != null, modifier = Modifier.fillMaxWidth(),
                    ) { Text("Import ${r.spending.size}") }
                }
            }
        }
    }
}
