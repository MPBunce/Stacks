package com.mpbunce.stacks.core

import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min

/** One deposit into savings. */
data class SaveEvent(val date: Long, val amount: Double, val skipped: Boolean = false)

/** A badge to earn by saving. [value] counts up toward [target]. */
data class Badge(
    val id: String, val title: String, val detail: String, val symbol: String, val value: Double, val target: Double,
) {
    val earned: Boolean get() = value >= target
    val progress: Double get() = if (target > 0) min(value / target, 1.0) else 0.0
}

/**
 * The savings game, worked out from history every time (nothing extra is stored):
 * XP for every dollar-equivalent saved, each week with a save, each month on plan and each goal reached.
 */
class SaveGame(
    saves: List<SaveEvent>,
    val monthsOnPlan: Int = 0,
    val goalsSet: Int = 0,
    val goalsDone: Int = 0,
    val currency: String = "USD",
    now: Long = Cal.now(),
) {
    val unit: Double = unit(currency)
    val total: Double
    val biggest: Double
    val saveCount: Int
    val weeksWithSaves: Int

    /** Weeks in a row with at least one save, counting this week if you've saved, else from last week. */
    val streak: Int
    val bestStreak: Int
    val savedThisWeek: Boolean

    /** Buys skipped (and saved instead) through the "Should I buy it?" check. */
    val skips: Int
    val xp: Int

    init {
        val real = saves.filter { it.amount > 0 }
        total = real.sumOf { it.amount }
        biggest = real.maxOfOrNull { it.amount } ?: 0.0
        saveCount = real.size
        skips = real.count { it.skipped }

        val weeks = real.map { Cal.startOfWeek(it.date) }.toSet()
        weeksWithSaves = weeks.size
        val thisWeek = Cal.startOfWeek(now)
        savedThisWeek = weeks.contains(thisWeek)
        var cursor = if (savedThisWeek) thisWeek else Cal.addWeeks(thisWeek, -1)
        var run = 0
        while (weeks.contains(cursor)) { run++; cursor = Cal.addWeeks(cursor, -1) }
        streak = run

        var best = 0
        var current = 0
        var previous: Long? = null
        for (week in weeks.sorted()) {
            current = if (previous != null && Cal.addWeeks(previous, 1) == week) current + 1 else 1
            best = max(best, current)
            previous = week
        }
        bestStreak = best

        xp = floor(total / unit).toInt() + weeksWithSaves * XP_PER_WEEK + monthsOnPlan * XP_PER_MONTH_ON_PLAN + goalsDone * XP_PER_GOAL
    }

    val level: Int get() = level(xp)
    val levelFloor: Int get() = floorOf(level)
    val nextLevelAt: Int get() = floorOf(level + 1)
    val xpToNext: Int get() = nextLevelAt - xp
    val levelProgress: Double get() = (xp - levelFloor).toDouble() / max(nextLevelAt - levelFloor, 1)

    /** XP one more save of [amount] would add (including a new week, if this week has none yet). */
    fun xpFor(save: Double): Int = floor(max(save, 0.0) / unit).toInt() + (if (savedThisWeek) 0 else XP_PER_WEEK)

    val badges: List<Badge>
        get() {
            val t = total
            val lv = level.toDouble()
            fun cash(x: Double) = Currency.format(x * unit, currency, 0)
            return listOf(
                Badge("first", "First save", "Put money in savings once", "🌱", saveCount.toDouble(), 1.0),
                Badge("100", "${cash(100.0)} saved", "Save ${cash(100.0)} in total", "💵", t, 100 * unit),
                Badge("1k", "1k club", "Save ${cash(1000.0)} in total", "💰", t, 1000 * unit),
                Badge("5k", "5k club", "Save ${cash(5000.0)} in total", "🏦", t, 5000 * unit),
                Badge("10k", "10k club", "Save ${cash(10000.0)} in total", "👑", t, 10000 * unit),
                Badge("big", "Big drop", "Save ${cash(500.0)} in one go", "⬇️", biggest, 500 * unit),
                Badge("s4", "On a roll", "Save 4 weeks in a row", "🔥", bestStreak.toDouble(), 4.0),
                Badge("s12", "Habit formed", "Save 12 weeks in a row", "🔥", bestStreak.toDouble(), 12.0),
                Badge("s26", "Half a year", "Save 26 weeks in a row", "📅", bestStreak.toDouble(), 26.0),
                Badge("goal", "Dreamer", "Set a savings goal", "🎯", goalsSet.toDouble(), 1.0),
                Badge("goal1", "Goal getter", "Reach a goal", "🏁", goalsDone.toDouble(), 1.0),
                Badge("goal3", "Hat trick", "Reach 3 goals", "🏆", goalsDone.toDouble(), 3.0),
                Badge("plan1", "On plan", "Finish a month within plan", "✅", monthsOnPlan.toDouble(), 1.0),
                Badge("plan6", "Steady hands", "Finish 6 months within plan", "🛡️", monthsOnPlan.toDouble(), 6.0),
                Badge("skip3", "Willpower", "Skip 3 buys and save the money instead", "✋", skips.toDouble(), 3.0),
                Badge("lv5", "Level 5", "Reach level 5", "⭐", lv, 5.0),
                Badge("lv10", "Level 10", "Reach level 10", "🌟", lv, 10.0),
            )
        }

    val earnedBadges: List<Badge> get() = badges.filter { it.earned }

    /** The locked badge closest to being earned. */
    val nextBadge: Badge? get() = badges.filter { !it.earned }.maxByOrNull { it.progress }

    // region Stickers

    /** One sticker per finished month on plan, goal reached, 2 badges and 3 levels. */
    val collectionPoints: Int get() = monthsOnPlan + goalsDone + earnedBadges.size / 2 + (level - 1) / 3

    val unlockedCollectibles: List<Collectible>
        get() = Collectible.all.take(min(collectionPoints, Collectible.all.size))

    // endregion

    companion object {
        const val XP_PER_WEEK = 50
        const val XP_PER_MONTH_ON_PLAN = 150
        const val XP_PER_GOAL = 300

        /** XP needed to reach each level; level 1 starts at 0. */
        val thresholds = listOf(0, 100, 250, 500, 850, 1300, 1900, 2650, 3600, 4800, 6300, 8100, 10300, 13000, 16500)

        const val collectionRules =
            "You unlock a sticker for each month you finish on plan, each goal you reach, every 2 badges and every 3 levels."

        /** How much of a currency counts as one XP, so a ¥ or ₩ saver levels at the same pace as a $ saver. */
        fun unit(currency: String): Double = when (currency) {
            "JPY" -> 100.0
            "KRW" -> 1000.0
            "INR" -> 50.0
            "MXN", "ZAR" -> 20.0
            "SEK", "NOK" -> 10.0
            "CNY", "HKD", "BRL", "DKK" -> 5.0
            "AED" -> 3.0
            else -> 1.0
        }

        fun level(xp: Int): Int {
            val last = thresholds.last()
            if (xp >= last) return thresholds.size + (xp - last) / 4000
            return thresholds.indexOfLast { xp >= it } + 1
        }

        fun floorOf(level: Int): Int =
            if (level <= thresholds.size) thresholds[level - 1] else thresholds.last() + (level - thresholds.size) * 4000
    }
}

/** A sticker for the collection. Unlocked in order as you make progress; nothing extra is stored. */
data class Collectible(val id: String, val emoji: String, val name: String, val rarity: Rarity) {
    enum class Rarity(val title: String) { Common("Common"), Rare("Rare"), Epic("Epic"), Legendary("Legendary") }

    companion object {
        val all = listOf(
            Collectible("toast", "🍞", "Toast", Rarity.Common),
            Collectible("coin", "🪙", "Lucky coin", Rarity.Common),
            Collectible("seed", "🌱", "Sprout", Rarity.Common),
            Collectible("croissant", "🥐", "Croissant", Rarity.Common),
            Collectible("piggy", "🐷", "Piggy", Rarity.Common),
            Collectible("clover", "🍀", "Clover", Rarity.Common),
            Collectible("bagel", "🥯", "Bagel", Rarity.Common),
            Collectible("snail", "🐌", "Slow & steady", Rarity.Common),
            Collectible("baguette", "🥖", "Baguette", Rarity.Rare),
            Collectible("cactus", "🌵", "Cactus", Rarity.Rare),
            Collectible("donut", "🍩", "Donut", Rarity.Rare),
            Collectible("bag", "💰", "Money bag", Rarity.Rare),
            Collectible("sunflower", "🌻", "Sunflower", Rarity.Rare),
            Collectible("owl", "🦉", "Wise owl", Rarity.Rare),
            Collectible("cupcake", "🧁", "Cupcake", Rarity.Epic),
            Collectible("rocket", "🚀", "Rocket", Rarity.Epic),
            Collectible("magnet", "🧲", "Money magnet", Rarity.Epic),
            Collectible("rainbow", "🌈", "Rainbow", Rarity.Epic),
            Collectible("ball", "🔮", "Crystal ball", Rarity.Epic),
            Collectible("gem", "💎", "Diamond", Rarity.Legendary),
            Collectible("unicorn", "🦄", "Unicorn", Rarity.Legendary),
            Collectible("dragon", "🐉", "Dragon hoard", Rarity.Legendary),
            Collectible("crown", "👑", "Crown", Rarity.Legendary),
            Collectible("trophy", "🏆", "Hall of fame", Rarity.Legendary),
        )
    }
}

/** What one save earned. */
data class Reward(
    val xp: Int, val level: Int, val leveledUp: Boolean, val newBadges: List<Badge>,
    val newCollectibles: List<Collectible>, val goalDone: String?, val streak: Int, val streakGrew: Boolean,
) {
    val isBig: Boolean get() = leveledUp || newBadges.isNotEmpty() || newCollectibles.isNotEmpty() || goalDone != null
}

/** Where the reward bookkeeping is kept (SharedPreferences in the app, a map in tests). */
interface KeyValueStore {
    fun getInt(key: String): Int
    fun putInt(key: String, value: Int)
    fun getStrings(key: String): Set<String>
    fun putStrings(key: String, value: Set<String>)
}

class MemoryStore : KeyValueStore {
    private val ints = HashMap<String, Int>()
    private val strings = HashMap<String, Set<String>>()
    override fun getInt(key: String) = ints[key] ?: 0
    override fun putInt(key: String, value: Int) { ints[key] = value }
    override fun getStrings(key: String) = strings[key] ?: emptySet()
    override fun putStrings(key: String, value: Set<String>) { strings[key] = value }
}

/** Works out what a save earned. Big moments (level-ups, badges, stickers) are celebrated once, even if XP drops and comes back. */
object RewardCenter {
    private const val BEST_LEVEL = "bestLevel"
    private const val CELEBRATED = "celebratedBadges"
    private const val STICKERS = "bestStickerCount"

    fun award(before: SaveGame, after: SaveGame, goalDone: String?, store: KeyValueStore): Reward? {
        val bestLevel = max(store.getInt(BEST_LEVEL), before.level)
        val celebrated = store.getStrings(CELEBRATED).toMutableSet()
        celebrated.addAll(before.earnedBadges.map { it.id })
        val newBadges = after.earnedBadges.filter { it.id !in celebrated }
        val stickersSeen = max(store.getInt(STICKERS), before.unlockedCollectibles.size)
        val newStickers = after.unlockedCollectibles.drop(stickersSeen)
        store.putInt(STICKERS, max(stickersSeen, after.unlockedCollectibles.size))
        store.putInt(BEST_LEVEL, max(bestLevel, after.level))
        store.putStrings(CELEBRATED, celebrated + after.earnedBadges.map { it.id })

        val reward = Reward(
            after.xp - before.xp, after.level, after.level > bestLevel, newBadges, newStickers, goalDone,
            after.streak, after.streak > before.streak,
        )
        return if (reward.xp > 0 || reward.isBig) reward else null
    }
}
