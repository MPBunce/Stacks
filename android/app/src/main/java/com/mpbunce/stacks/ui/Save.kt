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
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Scaffold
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
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.mpbunce.stacks.AppViewModel
import com.mpbunce.stacks.Overlay
import com.mpbunce.stacks.core.Badge
import com.mpbunce.stacks.core.Cal
import com.mpbunce.stacks.core.GameState
import com.mpbunce.stacks.core.Ledger
import com.mpbunce.stacks.core.QuickAdd
import com.mpbunce.stacks.core.SaveGame
import com.mpbunce.stacks.core.SavingsGoal
import com.mpbunce.stacks.core.money
import com.mpbunce.stacks.core.shortMoney

/** The Save tab: level, streak, badges, goals and debts, stickers. */
@Composable
fun VaultScreen(vm: AppViewModel) {
    val ledger by vm.ledger.collectAsState()
    val prefs by vm.prefs.collectAsState()
    val g = GameState.make(ledger)
    val goals = ledger.goals.filter { !it.isDebt }
    val debts = prefs.payoff.sorted(ledger.goals, ledger)
    val paidDebts = ledger.goals.filter { it.isDebt && ledger.isDone(it) }

    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(start = 16.dp, end = 16.dp, top = 16.dp, bottom = 96.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Card {
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                Column {
                    Text("Level ${g.level}", fontSize = 30.sp, fontWeight = FontWeight.Bold, color = MaterialTheme.colorScheme.primary)
                    Caption("${g.xp} XP · ${g.xpToNext} to level ${g.level + 1}")
                }
                Column(horizontalAlignment = Alignment.End) {
                    Text(g.total.shortMoney, fontSize = 22.sp, fontWeight = FontWeight.Bold)
                    Caption("saved in total")
                }
            }
            Bar(g.levelProgress, MaterialTheme.colorScheme.primary)
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                Text(if (g.streak > 0) "🔥 ${g.streak}-week streak" else "No streak yet", fontWeight = FontWeight.Medium)
                Caption(if (g.savedThisWeek) "Saved this week" else "Save by the end of the week")
            }
            if (g.bestStreak > g.streak) Caption("Best streak: ${g.bestStreak} weeks")
            Button(onClick = { vm.open(Overlay.AddEntry(saving = true)) }, modifier = Modifier.fillMaxWidth()) { Text("Save money") }
        }

        Card {
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                SectionLabel("Goals")
                Text("New goal", color = MaterialTheme.colorScheme.primary, modifier = Modifier.clickableNoRipple { vm.open(Overlay.GoalEditor()) })
            }
            if (goals.isEmpty()) Caption("Set something to save toward: a trip, an emergency fund.")
            goals.forEach { GoalRow(it, ledger) { vm.open(Overlay.GoalDetail(it.id)) } }
        }

        Card {
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                SectionLabel("Debts")
                Text("Add debt", color = MaterialTheme.colorScheme.primary, modifier = Modifier.clickableNoRipple { vm.open(Overlay.GoalEditor(debt = true)) })
            }
            if (debts.isEmpty() && paidDebts.isEmpty()) Caption("Track a loan or card and watch it shrink.")
            if (debts.isNotEmpty()) {
                Chips(com.mpbunce.stacks.core.PayoffOrder.values().toList(), prefs.payoff, { it.title }, { vm.setPayoff(it) })
                Caption(prefs.payoff.blurb)
            }
            debts.forEachIndexed { i, d ->
                GoalRow(d, ledger, tag = if (i == 0) "Pay first" else null) { vm.open(Overlay.GoalDetail(d.id)) }
            }
            paidDebts.forEach { GoalRow(it, ledger) { vm.open(Overlay.GoalDetail(it.id)) } }
        }

        Card {
            SectionLabel("Badges · ${g.earnedBadges.size}/${g.badges.size}")
            g.nextBadge?.let { Caption("Next: ${it.title} (${(it.progress * 100).toInt()}%)") }
            g.badges.chunked(2).forEach { pair ->
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    pair.forEach { BadgeTile(it, Modifier.weight(1f)) }
                    if (pair.size == 1) Column(Modifier.weight(1f)) {}
                }
            }
        }

        Card(onClick = { vm.open(Overlay.Collection) }) {
            SectionLabel("Sticker collection")
            Text("${g.unlockedCollectibles.size} of ${com.mpbunce.stacks.core.Collectible.all.size} unlocked", fontWeight = FontWeight.Medium)
            Text(g.unlockedCollectibles.joinToString(" ") { it.emoji }.ifEmpty { "Nothing yet" }, fontSize = 22.sp)
        }
    }
}

@Composable
private fun BadgeTile(b: Badge, modifier: Modifier) {
    Column(
        modifier.padding(vertical = 4.dp), verticalArrangement = Arrangement.spacedBy(4.dp),
    ) {
        Text(if (b.earned) b.symbol else "🔒", fontSize = 24.sp)
        Text(b.title, fontWeight = FontWeight.SemiBold, color = if (b.earned) MaterialTheme.colorScheme.onSurface else MaterialTheme.colorScheme.onSurfaceVariant)
        Caption(b.detail)
        if (!b.earned) Bar(b.progress, MaterialTheme.colorScheme.primary)
    }
}

@Composable
private fun GoalRow(g: SavingsGoal, ledger: Ledger, tag: String? = null, onClick: () -> Unit) {
    val saved = ledger.saved(g)
    Column(Modifier.fillMaxWidth().clickableNoRipple(onClick), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text("${g.symbol} ${g.name}", fontWeight = FontWeight.Medium)
            Text("${saved.shortMoney} / ${g.target.shortMoney}", color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        Bar(ledger.progress(g), if (ledger.isDone(g)) Palette.good else MaterialTheme.colorScheme.primary)
        if (tag != null) Pill(tag, Palette.warn)
        if (ledger.isDone(g)) Caption(g.doneText, color = Palette.good)
    }
}

fun Modifier.clickableNoRipple(onClick: () -> Unit): Modifier = this.clickable(onClick = onClick)

@Composable
fun GoalEditorScreen(vm: AppViewModel, o: Overlay.GoalEditor) {
    val ledger by vm.ledger.collectAsState()
    val existing = o.goalId?.let { id -> ledger.goals.firstOrNull { it.id == id } }
    val debt = existing?.isDebt ?: o.debt
    var name by remember(existing?.id) { mutableStateOf(existing?.name ?: "") }
    var target by remember(existing?.id) { mutableStateOf(existing?.let { QuickAdd.text(it.target) } ?: "") }
    var apr by remember(existing?.id) { mutableStateOf(existing?.apr?.takeIf { it > 0 }?.let { QuickAdd.text(it) } ?: "") }
    var symbol by remember(existing?.id) { mutableStateOf(existing?.symbol ?: if (debt) SavingsGoal.debtSymbols[0] else SavingsGoal.symbols[0]) }
    var deadline by remember(existing?.id) { mutableStateOf(existing?.deadline) }
    var confirmDelete by remember { mutableStateOf(false) }

    Scaffold(topBar = {
        TopBar(if (existing != null) "Edit" else if (debt) "New debt" else "New goal", vm::back) {
            if (existing != null) IconButton(onClick = { confirmDelete = true }) { Icon(Icons.Default.Delete, "Delete") }
        }
    }) { pad ->
        Column(Modifier.padding(pad).verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            TextInput(name, { name = it }, if (debt) "Debt name" else "Goal name", Modifier.fillMaxWidth())
            MoneyField(target, { target = it }, if (debt) "Amount owed" else "Target amount", Modifier.fillMaxWidth())
            if (debt) MoneyField(apr, { apr = it }, "Interest rate (APR %)", Modifier.fillMaxWidth())
            Chips(if (debt) SavingsGoal.debtSymbols else SavingsGoal.symbols, symbol, { it }, { symbol = it })
            if (!debt) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text(deadline?.let { "Deadline: ${longDate(it)}" } ?: "No deadline")
                    OutlinedButton(onClick = { deadline = Cal.addMonths(deadline ?: Cal.now(), 1) }) { Text("+1 month") }
                    if (deadline != null) TextButton(onClick = { deadline = null }) { Text("Clear") }
                }
            }
            Button(
                onClick = {
                    val g = existing ?: SavingsGoal(name.trim(), target.amount()).also { it.isDebt = debt }
                    g.name = name.trim(); g.target = target.amount(); g.symbol = symbol
                    g.deadline = if (debt) null else deadline; g.apr = if (debt) apr.amount() else 0.0
                    vm.saveGoal(g); vm.back()
                },
                enabled = name.isNotBlank() && target.amount() > 0, modifier = Modifier.fillMaxWidth(),
            ) { Text("Save") }
        }
    }
    if (confirmDelete && existing != null) AlertDialog(
        onDismissRequest = { confirmDelete = false },
        title = { Text("Delete ${existing.name}?") },
        text = { Text("The money you put toward it stays in your history.") },
        confirmButton = { TextButton(onClick = { confirmDelete = false; vm.deleteGoal(existing); vm.closeAll() }) { Text("Delete", color = MaterialTheme.colorScheme.error) } },
        dismissButton = { TextButton(onClick = { confirmDelete = false }) { Text("Cancel") } },
    )
}

@Composable
fun GoalDetailScreen(vm: AppViewModel, o: Overlay.GoalDetail) {
    val ledger by vm.ledger.collectAsState()
    val g = ledger.goals.firstOrNull { it.id == o.goalId }
    if (g == null) { vm.back(); return }
    val saved = ledger.saved(g)
    Scaffold(topBar = { TopBar(g.name, vm::back) { TextButton(onClick = { vm.open(Overlay.GoalEditor(g.id)) }) { Text("Edit") } } }) { pad ->
        Column(Modifier.fillMaxSize().padding(pad).verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
            Card {
                Text("${g.symbol} ${saved.money}", fontSize = 30.sp, fontWeight = FontWeight.Bold)
                Caption("${g.progressNoun} of ${g.target.money}")
                Bar(ledger.progress(g), if (ledger.isDone(g)) Palette.good else MaterialTheme.colorScheme.primary)
                if (ledger.isDone(g)) Text(g.doneText, color = Palette.good, fontWeight = FontWeight.Bold)
                else {
                    KeyRow("Remaining", ledger.remaining(g).money)
                    ledger.weeklyNeeded(g)?.let { KeyRow("Needed per week", it.money) }
                    ledger.projectedFinish(g)?.let { KeyRow("At your pace", longDate(it)) }
                    if (g.isDebt && g.apr > 0) KeyRow("Interest per month", ledger.monthlyInterest(g).money)
                }
                if (!ledger.isDone(g)) Button(onClick = { vm.open(Overlay.AddEntry(saving = true, goalId = g.id)) }, modifier = Modifier.fillMaxWidth()) { Text(g.addVerb) }
            }
            Card {
                SectionLabel(if (g.isDebt) "Payments" else "Saves")
                val saves = ledger.saves(g)
                if (saves.isEmpty()) Caption("Nothing yet.")
                saves.forEach { e -> ExpenseLine(e, ledger) { vm.open(Overlay.AddEntry(editId = e.id)) } }
            }
        }
    }
}

@Composable
fun CollectionScreen(vm: AppViewModel) {
    val ledger by vm.ledger.collectAsState()
    val g = GameState.make(ledger)
    val unlocked = g.unlockedCollectibles.map { it.id }.toSet()
    Scaffold(topBar = { TopBar("Sticker collection", vm::back) }) { pad ->
        Column(Modifier.fillMaxSize().padding(pad).verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Caption(SaveGame.collectionRules)
            com.mpbunce.stacks.core.Collectible.all.chunked(4).forEach { row ->
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    row.forEach { c ->
                        Card(Modifier.weight(1f)) {
                            Text(if (c.id in unlocked) c.emoji else "❔", fontSize = 28.sp, textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth())
                            Text(if (c.id in unlocked) c.name else "???", fontSize = 11.sp, textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth())
                            Caption(c.rarity.title, Modifier.fillMaxWidth())
                        }
                    }
                }
            }
        }
    }
}

@Composable
fun LevelUpDialog(reward: com.mpbunce.stacks.core.Reward, onDismiss: () -> Unit) {
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(if (reward.leveledUp) "Level ${reward.level}!" else "Nice save!") },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text("+${reward.xp} XP", fontWeight = FontWeight.Bold)
                reward.goalDone?.let { Text("🏁 Goal reached: $it") }
                reward.newBadges.forEach { Text("${it.symbol} Badge: ${it.title}") }
                reward.newCollectibles.forEach { Text("${it.emoji} New sticker: ${it.name} (${it.rarity.title})") }
                if (reward.streakGrew) Text("🔥 ${reward.streak}-week streak")
            }
        },
        confirmButton = { TextButton(onClick = onDismiss) { Text("Nice") } },
    )
}
