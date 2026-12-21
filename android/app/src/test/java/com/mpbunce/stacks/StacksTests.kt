package com.mpbunce.stacks

import com.mpbunce.stacks.core.ActivitySearch
import com.mpbunce.stacks.core.Budget
import com.mpbunce.stacks.core.BudgetCategory
import com.mpbunce.stacks.core.Cal
import com.mpbunce.stacks.core.CsvImport
import com.mpbunce.stacks.core.Currency
import com.mpbunce.stacks.core.Expense
import com.mpbunce.stacks.core.GameState
import com.mpbunce.stacks.core.Ledger
import com.mpbunce.stacks.core.MemoryStore
import com.mpbunce.stacks.core.MonthSummary
import com.mpbunce.stacks.core.PayoffOrder
import com.mpbunce.stacks.core.PlanHistory
import com.mpbunce.stacks.core.QuickAdd
import com.mpbunce.stacks.core.RecurringEngine
import com.mpbunce.stacks.core.RecurringExpense
import com.mpbunce.stacks.core.RepeatFrequency
import com.mpbunce.stacks.core.RewardCenter
import com.mpbunce.stacks.core.SaveEvent
import com.mpbunce.stacks.core.SaveGame
import com.mpbunce.stacks.core.SavingsGoal
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import java.time.Instant
import java.time.ZoneId
import java.time.temporal.WeekFields
import java.util.Locale

abstract class BaseTest {
    @Before
    fun setUp() {
        Locale.setDefault(Locale.US)
        Cal.zone = ZoneId.of("UTC")
        Cal.week = WeekFields.of(Locale.US) // weeks start Sunday
        Currency.override = "USD"
    }
}

/** Fixed "now": Thursday 10 Dec 2026. */
class SaveGameTests : BaseTest() {
    private val now = Instant.parse("2026-12-10T12:00:00Z").toEpochMilli()
    private fun day(ago: Int) = Cal.addDays(now, -ago)
    private fun game(saves: List<Pair<Int, Double>>, months: Int = 0, goalsSet: Int = 0, goalsDone: Int = 0, currency: String = "USD") =
        SaveGame(saves.map { SaveEvent(day(it.first), it.second) }, months, goalsSet, goalsDone, currency, now)

    @Test fun emptyHistoryStartsAtLevelOne() {
        val g = game(emptyList())
        assertEquals(1, g.level); assertEquals(0, g.xp); assertEquals(0, g.streak)
    }

    @Test fun streakCountsThisWeekAndTheWeeksBefore() {
        val g = game(listOf(0 to 50.0, 7 to 20.0, 14 to 30.9, 35 to 10.0))
        assertEquals(3, g.streak); assertEquals(3, g.bestStreak); assertTrue(g.savedThisWeek)
        assertEquals(110 + 4 * SaveGame.XP_PER_WEEK, g.xp)
    }

    @Test fun streakStaysAliveUntilTheWeekEnds() {
        val g = game(listOf(7 to 1.0, 14 to 1.0))
        assertEquals(2, g.streak); assertFalse(g.savedThisWeek)
    }

    @Test fun missedWeekBreaksTheStreak() {
        val g = game(listOf(21 to 1.0))
        assertEquals(0, g.streak); assertEquals(1, g.bestStreak)
    }

    @Test fun previewIncludesTheNewWeekBonusOnlyOnce() {
        assertEquals(25 + SaveGame.XP_PER_WEEK, game(listOf(7 to 1.0)).xpFor(25.0))
        assertEquals(25, game(listOf(0 to 1.0)).xpFor(25.0))
    }

    @Test fun levelThresholds() {
        assertEquals(1, SaveGame.level(99)); assertEquals(2, SaveGame.level(100))
        assertEquals(15, SaveGame.level(16_500)); assertEquals(16, SaveGame.level(20_500))
        assertEquals(20_500, SaveGame.floorOf(16))
    }

    @Test fun progressWithinALevel() {
        val g = game(listOf(0 to 125.0)) // 125 + 50 = 175 XP, halfway through level 2 (100–250)
        assertEquals(2, g.level); assertEquals(0.5, g.levelProgress, 0.001); assertEquals(75, g.xpToNext)
    }

    @Test fun badges() {
        assertEquals(listOf("first", "100"), game(listOf(0 to 50.0, 7 to 20.0, 14 to 30.9)).earnedBadges.map { it.id })
        val ids = game(listOf(0 to 600.0), months = 1, goalsSet = 1, goalsDone = 1).earnedBadges.map { it.id }
        assertTrue("big" in ids && "goal1" in ids && "plan1" in ids)
    }

    @Test fun negativeAmountsAreIgnored() = assertEquals(0, game(listOf(0 to -5.0)).saveCount)

    @Test fun yenEarnsXPAtTheSamePaceAsDollars() {
        val dollars = game(listOf(0 to 100.0)); val yen = game(listOf(0 to 10_000.0), currency = "JPY")
        assertEquals(dollars.xp, yen.xp); assertEquals(dollars.level, yen.level)
        assertEquals(dollars.xpFor(50.0), yen.xpFor(5_000.0))
    }

    @Test fun wonDoesNotMaxOutOnOneSave() = assertTrue(game(listOf(0 to 1_000_000.0), currency = "KRW").level < 10)

    @Test fun moneyBadgesScaleWithTheCurrency() {
        val yen = game(listOf(0 to 9_999.0), currency = "JPY")
        assertFalse("100" in yen.earnedBadges.map { it.id })
        assertTrue("100" in game(listOf(0 to 10_000.0), currency = "JPY").earnedBadges.map { it.id })
        assertTrue(yen.badges.first { it.id == "100" }.detail.contains("10,000"))
    }

    @Test fun unknownCurrenciesCountOneToOne() {
        assertEquals(1.0, SaveGame.unit("XYZ"), 0.0); assertEquals(1.0, SaveGame.unit("EUR"), 0.0)
    }

    @Test fun stickersUnlockWithProgress() {
        assertTrue(SaveGame(emptyList()).unlockedCollectibles.isEmpty())
        val some = SaveGame(listOf(SaveEvent(Cal.now(), 1000.0)), monthsOnPlan = 2, goalsSet = 1, goalsDone = 1)
        assertEquals(some.collectionPoints, some.unlockedCollectibles.size)
        assertEquals("toast", some.unlockedCollectibles.first().id)
    }

    @Test fun skippedBuysCountForWillpower() {
        val g = SaveGame((0 until 3).map { SaveEvent(Cal.now(), 10.0, skipped = true) })
        assertEquals(3, g.skips); assertTrue("skip3" in g.earnedBadges.map { it.id })
    }
}

class RewardCenterTests : BaseTest() {
    private fun game(amount: Double) = SaveGame(if (amount > 0) listOf(SaveEvent(Cal.now(), amount)) else emptyList())

    @Test fun firstLevelUpIsCelebrated() {
        val r = RewardCenter.award(game(10.0), game(60.0), null, MemoryStore())!! // 60 → 110 XP: level 2
        assertTrue(r.leveledUp)
    }

    @Test fun regainingALevelIsNotCelebratedAgain() {
        val store = MemoryStore()
        RewardCenter.award(game(10.0), game(60.0), null, store)
        val again = RewardCenter.award(game(10.0), game(60.0), null, store)!!
        assertFalse(again.leveledUp); assertTrue(again.newBadges.isEmpty())
    }

    @Test fun badgesAreCelebratedOnce() {
        val store = MemoryStore()
        assertEquals(listOf("first"), RewardCenter.award(game(0.0), game(5.0), null, store)!!.newBadges.map { it.id })
        assertTrue(RewardCenter.award(game(0.0), game(5.0), null, store)!!.newBadges.isEmpty())
    }

    @Test fun newStickersAreCelebratedOnce() {
        val store = MemoryStore()
        val before = SaveGame(emptyList())
        val after = SaveGame(listOf(SaveEvent(Cal.now(), 5.0)), monthsOnPlan = 1)
        assertTrue(RewardCenter.award(before, after, null, store)!!.newCollectibles.isNotEmpty())
        assertTrue(RewardCenter.award(before, after, null, store)!!.newCollectibles.isEmpty())
    }
}

class GameStateTests : BaseTest() {
    private val expenses = Budget("Expenses", BudgetCategory.Expenses, 1_000.0).also { it.id = 1 }
    private val savings = Budget("Savings", BudgetCategory.Savings, 200.0).also { it.id = 2 }

    private fun monthsAgo(n: Int) = Cal.addDays(Cal.addMonths(Cal.currentMonth(), -n), 3)
    private fun add(list: MutableList<Expense>, amount: Double, b: Budget, ago: Int) {
        list.add(Expense("x", amount, monthsAgo(ago), b.id))
    }

    @Test fun countsFinishedMonthsWithinPlan() {
        val e = mutableListOf<Expense>()
        add(e, 500.0, expenses, 1) // within the 1,000 plan
        add(e, 1_500.0, expenses, 2) // over
        add(e, 50.0, savings, 3) // only a save: active and within plan
        add(e, 100.0, expenses, 0) // this month isn't finished yet
        assertEquals(2, GameState.monthsOnPlan(Ledger(listOf(expenses, savings), e)))
    }

    @Test fun incomeSetsThePlan() {
        val e = mutableListOf<Expense>()
        add(e, 900.0, expenses, 1)
        // Income 1,000 minus the 200 savings target leaves 800 to spend, so 900 is over.
        assertEquals(0, GameState.monthsOnPlan(Ledger(listOf(expenses, savings), e, income = 1_000.0)))
    }

    @Test fun gameUpdatesWhenASaveIsAdded() {
        val e = mutableListOf<Expense>()
        val before = GameState.make(Ledger(listOf(expenses, savings), e))
        e.add(Expense("save", 40.0, Cal.now(), savings.id))
        assertEquals(before.total + 40, GameState.make(Ledger(listOf(expenses, savings), e)).total, 0.0001)
    }
}

class PlanTests : BaseTest() {
    @Test fun limitHistoryKeepsPastMonths() {
        val b = Budget("Fun", BudgetCategory.Fun, 400.0)
        val march = Instant.parse("2026-03-15T00:00:00Z").toEpochMilli()
        b.setLimit(300.0, now = march)
        assertEquals(400.0, b.limitIn(Instant.parse("2026-02-10T00:00:00Z").toEpochMilli()), 0.0)
        assertEquals(300.0, b.limitIn(Instant.parse("2026-03-01T00:00:00Z").toEpochMilli()), 0.0)
        assertEquals(300.0, b.limitIn(Instant.parse("2026-09-01T00:00:00Z").toEpochMilli()), 0.0)
        assertEquals("000000:400.0;202603:300.0", b.limitLog)
        assertEquals(b.limitLog, PlanHistory(b.limitLog).text)
    }

    @Test fun summaryTreatsSavingsAsSavedNotSpent() {
        val fun_ = Budget("Fun", BudgetCategory.Fun, 300.0).also { it.id = 1 }
        val save = Budget("Savings", BudgetCategory.Savings, 500.0).also { it.id = 2 }
        val m = Cal.currentMonth()
        val e = listOf(Expense("a", 120.0, m, 1), Expense("b", 75.0, m, 2))
        val s = MonthSummary(Ledger(listOf(fun_, save), e, income = 2_000.0), m)
        assertEquals(120.0, s.spending, 0.0); assertEquals(75.0, s.saved, 0.0)
        assertEquals(1_500.0, s.spendable, 0.0); assertEquals(1_380.0, s.remaining, 0.0)
        assertFalse(s.isOver)
    }

    @Test fun noIncomeFallsBackToTheLimits() {
        val b = Budget("Fun", BudgetCategory.Fun, 300.0)
        assertEquals(300.0, MonthSummary(Ledger(listOf(b)), Cal.currentMonth()).spendable, 0.0)
    }

    @Test fun recurringMakesEachDueOccurrenceOnce() {
        val start = Instant.parse("2026-01-31T00:00:00Z").toEpochMilli()
        val rent = RecurringExpense("Rent", 900.0, RepeatFrequency.Monthly, start, budgetId = 1)
        val now = Instant.parse("2026-04-15T00:00:00Z").toEpochMilli()
        val made = RecurringEngine.process(listOf(rent), now)
        assertEquals(3, made.size) // Jan 31, Feb 28, Mar 31
        assertEquals(listOf(31, 28, 31), made.map { Cal.dayOfMonth(it.date) })
        assertEquals(0, RecurringEngine.process(listOf(rent), now).size)
    }

    @Test fun pausedItemsMakeNothingAndResumingSkipsTheGap() {
        val start = Instant.parse("2026-01-01T00:00:00Z").toEpochMilli()
        val item = RecurringExpense("Gym", 20.0, RepeatFrequency.Weekly, start, budgetId = 1)
        item.setPaused(true)
        val later = Instant.parse("2026-02-01T00:00:00Z").toEpochMilli()
        assertTrue(RecurringEngine.process(listOf(item), later).isEmpty())
        item.setPaused(false, later)
        assertTrue(RecurringEngine.process(listOf(item), later).isEmpty())
    }

    @Test fun payoffOrders() {
        fun debt(id: Long, name: String, owed: Double, apr: Double) = SavingsGoal(name, owed).also { it.id = id; it.isDebt = true; it.apr = apr }
        val card = debt(1, "Card", 2000.0, 24.0); val car = debt(2, "Car", 900.0, 5.0); val phone = debt(3, "Phone", 100.0, 0.0)
        val ledger = Ledger(goals = listOf(card, car, phone), expenses = listOf(Expense("Phone", 100.0, budgetId = null, goalId = 3)))
        val all = listOf(card, car, phone)
        assertEquals(listOf("Car", "Card"), PayoffOrder.Snowball.sorted(all, ledger).map { it.name })
        assertEquals(listOf("Card", "Car"), PayoffOrder.Avalanche.sorted(all, ledger).map { it.name })
        assertEquals(40.0, ledger.monthlyInterest(card), 0.01)
    }

    @Test fun quickAddHelpers() {
        assertEquals("5", QuickAdd.text(5.0)); assertEquals("18.50", QuickAdd.text(18.5))
        assertEquals("12.57", QuickAdd.numbersOnly("1a2,5.7"))
        val now = Cal.now()
        val h = listOf(
            Expense("Coffee", 4.0, now, 1), Expense("coffee ", 4.5, Cal.addDays(now, -1), 1), Expense("Lunch", 9.0, now, 1),
            Expense("Old", 1.0, Cal.addDays(now, -200), 1),
        )
        val f = QuickAdd.frequent(h, now)
        assertEquals(listOf("Coffee", "Lunch"), f.map { it.title })
        assertEquals("Coffee", QuickAdd.lastUse(" COFFEE", h)?.title)
        assertNull(QuickAdd.lastUse("", h))
    }

    @Test fun searchesNameNoteBudgetAndAmount() {
        val fun_ = Budget("Fun money", BudgetCategory.Fun, 300.0).also { it.id = 1 }
        val bills = Budget("Expenses", BudgetCategory.Expenses, 1500.0).also { it.id = 2 }
        val coffee = Expense("Coffee", 4.5, Cal.now(), 1, note = "with Sam")
        val rent = Expense("Rent", 1200.0, Cal.now(), 2)
        val old = Expense("Coffee", 5.0, Cal.addDays(Cal.now(), -90), 1)
        val all = listOf(coffee, rent, old)
        val l = Ledger(listOf(fun_, bills), all)
        assertEquals(2, ActivitySearch.filter(all, l, "coffee", null, null).size)
        assertEquals(listOf(coffee), ActivitySearch.filter(all, l, "coffee", null, Cal.now()))
        assertEquals(listOf(coffee), ActivitySearch.filter(all, l, "sam", null, null))
        assertEquals(listOf(coffee), ActivitySearch.filter(all, l, "4.50", null, null))
        assertEquals(2, ActivitySearch.filter(all, l, "fun coffee", null, null).size)
        assertEquals(listOf(rent), ActivitySearch.filter(all, l, "", bills, null))
        assertTrue(ActivitySearch.filter(all, l, "rent", fun_, null).isEmpty())
    }
}

class CsvImportTests : BaseTest() {
    private fun ymd(ms: Long) = Cal.at(ms).toLocalDate().toString()

    @Test fun signedAmountColumnWithNegativeSpending() {
        val r = CsvImport.parse(
            "Date,Description,Amount\n12/01/2026,COFFEE SHOP,-4.50\n12/02/2026,\"PAYROLL, ACME\",2500.00\n12/03/2026,GROCER,-82.10\n",
        )
        assertEquals(2, r.spending.size)
        assertEquals("COFFEE SHOP", r.spending[0].title); assertEquals(4.5, r.spending[0].amount, 0.0)
        assertEquals("2026-12-03", ymd(r.spending[1].date))
        assertEquals("PAYROLL, ACME", r.rows.first { !it.isSpending }.title)
    }

    @Test fun debitAndCreditColumns() {
        val r = CsvImport.parse("Transaction Date,Payee,Debit,Credit\n2026-11-30,Rent,980.00,\n2026-11-29,Refund,,12.00\n")
        assertEquals(listOf(980.0), r.spending.map { it.amount }); assertEquals(2, r.rows.size)
    }

    @Test fun dayFirstDatesAndEuropeanNumbers() {
        val r = CsvImport.parse("Datum;Omschrijving;Bedrag\n13/02/2026;Albert Heijn;-1.234,56\n01/03/2026;Koffie;-3,50\n")
        assertEquals(2, r.spending.size); assertEquals(1234.56, r.spending[0].amount, 0.0)
        assertEquals("2026-02-13", ymd(r.spending[0].date))
        assertEquals("2026-03-01", ymd(r.spending[1].date)) // day first, because 13/02 rules out month first
    }

    @Test fun readsStacksOwnExport() {
        val r = CsvImport.parse("Date,Name,Note,Budget,Subcategory,Amount,Currency\n2026-12-01,Coffee,,Fun money,,4.50,USD\n")
        assertTrue(r.hasBudgetColumn)
        assertEquals("Fun money", r.spending.first().budgetName); assertEquals(4.5, r.spending.first().amount, 0.0)
    }

    @Test fun numbers() {
        assertEquals(1234.56, CsvImport.number("$1,234.56")!!, 0.0)
        assertEquals(-12.5, CsvImport.number("(12.50)")!!, 0.0)
        assertEquals(12.5, CsvImport.number("12,50 €")!!, 0.0)
        assertNull(CsvImport.number(""))
    }

    @Test fun missingColumnsAreReported() {
        assertEquals(CsvImport.Failure.NoDateColumn, runCatching { CsvImport.parse("Name,Amount\nx,1\n") }.exceptionOrNull().let { (it as CsvImport.ImportException).failure })
        assertEquals(CsvImport.Failure.NoAmountColumn, runCatching { CsvImport.parse("Date,Name\n2026-01-01,x\n") }.exceptionOrNull().let { (it as CsvImport.ImportException).failure })
    }
}
