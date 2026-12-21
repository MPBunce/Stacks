package com.mpbunce.stacks

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.viewModels
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FloatingActionButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SnackbarDuration
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.SnackbarResult
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import com.mpbunce.stacks.ui.ActivityScreen
import com.mpbunce.stacks.ui.AddEntryScreen
import com.mpbunce.stacks.ui.BudgetDetailScreen
import com.mpbunce.stacks.ui.BudgetsScreen
import com.mpbunce.stacks.ui.CollectionScreen
import com.mpbunce.stacks.ui.GoalDetailScreen
import com.mpbunce.stacks.ui.GoalEditorScreen
import com.mpbunce.stacks.ui.ImpulseScreen
import com.mpbunce.stacks.ui.ImportScreen
import com.mpbunce.stacks.ui.LevelUpDialog
import com.mpbunce.stacks.ui.NewBudgetScreen
import com.mpbunce.stacks.ui.SettingsScreen
import com.mpbunce.stacks.ui.StacksTheme
import com.mpbunce.stacks.ui.StatsScreen
import com.mpbunce.stacks.ui.TodayScreen
import com.mpbunce.stacks.ui.VaultScreen

class MainActivity : ComponentActivity() {
    private val vm: AppViewModel by viewModels()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent { StacksTheme { Surface(Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) { Root(vm) } } }
    }

    override fun onStart() {
        super.onStart()
        vm.processRecurring()
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun Root(vm: AppViewModel) {
    val top = vm.overlays.lastOrNull()
    val ledger by vm.ledger.collectAsState()
    BackHandler(enabled = top != null) { vm.back() }
    val snackbar = remember { SnackbarHostState() }

    LaunchedEffect(vm.message) {
        val text = vm.message ?: return@LaunchedEffect
        val result = snackbar.showSnackbar(text, actionLabel = if (vm.undo != null) "Undo" else null, duration = SnackbarDuration.Short)
        if (result == SnackbarResult.ActionPerformed) vm.runUndo() else vm.clearUndo()
        vm.message = null
    }

    Box(Modifier.fillMaxSize()) {
        Scaffold(
            topBar = {
                androidx.compose.material3.TopAppBar(
                    title = { Text("Stacks", fontWeight = FontWeight.Bold) },
                    actions = { IconButton(onClick = { vm.open(Overlay.Settings) }) { Icon(Icons.Default.Settings, "Settings") } },
                )
            },
            bottomBar = {
                NavigationBar {
                    Tab.values().forEach { t ->
                        NavigationBarItem(selected = vm.tab == t, onClick = { vm.tab = t }, icon = { Text(tabIcon(t)) }, label = { Text(t.title) })
                    }
                }
            },
            floatingActionButton = {
                if (ledger.budgets.isNotEmpty()) FloatingActionButton(containerColor = MaterialTheme.colorScheme.primary, contentColor = MaterialTheme.colorScheme.onPrimary, onClick = { vm.open(Overlay.AddEntry(saving = vm.tab == Tab.Save)) }) { Icon(Icons.Default.Add, "Add") }
            },
        ) { pad ->
            Box(Modifier.padding(pad)) {
                when (vm.tab) {
                    Tab.Today -> TodayScreen(vm)
                    Tab.Save -> VaultScreen(vm)
                    Tab.Budgets -> BudgetsScreen(vm)
                    Tab.Stats -> StatsScreen(vm)
                }
            }
        }
        if (top != null) {
            // Each overlay is a full page above the tabs, with its own snackbar-free chrome.
            Surface(Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
                when (top) {
                    is Overlay.AddEntry -> AddEntryScreen(vm, top)
                    is Overlay.BudgetDetail -> BudgetDetailScreen(vm, top)
                    is Overlay.NewBudget -> NewBudgetScreen(vm)
                    Overlay.Activity -> ActivityScreen(vm)
                    is Overlay.GoalEditor -> GoalEditorScreen(vm, top)
                    is Overlay.GoalDetail -> GoalDetailScreen(vm, top)
                    Overlay.Impulse -> ImpulseScreen(vm)
                    Overlay.Settings -> SettingsScreen(vm)
                    Overlay.ImportCsv -> ImportScreen(vm)
                    Overlay.Collection -> CollectionScreen(vm)
                }
            }
        }
        androidx.compose.material3.SnackbarHost(snackbar, Modifier.align(androidx.compose.ui.Alignment.BottomCenter))
        vm.reward?.let { r -> LevelUpDialog(r) { vm.reward = null } }
    }
}

private fun tabIcon(t: Tab) = when (t) { Tab.Today -> "📅"; Tab.Save -> "🏦"; Tab.Budgets -> "🧮"; Tab.Stats -> "📊" }
