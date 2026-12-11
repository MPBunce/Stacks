import Foundation

/// One deposit into savings.
struct SaveEvent {
    var date: Date
    var amount: Double
    /// Money saved by skipping a buy in the "Should I buy it?" check.
    var skipped = false
}

/// A badge to earn by saving. `value` counts up toward `target`.
struct Badge: Identifiable, Equatable {
    let id: String
    let title: String
    let detail: String
    let symbol: String
    let value: Double
    let target: Double

    var earned: Bool { value >= target }
    var progress: Double { target > 0 ? min(value / target, 1) : 0 }
}

/// The savings game, worked out from history every time (nothing extra is stored):
/// XP for every dollar-equivalent saved, each week with a save, each month on plan and each goal reached.
struct SaveGame {
    /// How much of a currency counts as one XP, so a ¥ or ₩ saver levels at the same pace as a $ saver.
    /// Rounded on purpose: badge targets read as tidy amounts (¥10,000, not ¥15,234).
    static func unit(for currency: String) -> Double {
        switch currency {
        case "JPY": 100
        case "KRW": 1000
        case "INR": 50
        case "MXN", "ZAR": 20
        case "SEK", "NOK": 10
        case "CNY", "HKD", "BRL", "DKK": 5
        case "AED": 3
        default: 1
        }
    }

    let currency: String
    let unit: Double
    let total: Double
    let biggest: Double
    let saveCount: Int
    let weeksWithSaves: Int
    /// Weeks in a row with at least one save, counting this week if you've saved, else from last week.
    let streak: Int
    let bestStreak: Int
    let savedThisWeek: Bool
    let monthsOnPlan: Int
    let goalsSet: Int
    let goalsDone: Int
    /// Buys skipped (and saved instead) through the "Should I buy it?" check.
    let skips: Int
    let xp: Int

    static let xpPerWeek = 50
    static let xpPerMonthOnPlan = 150
    static let xpPerGoal = 300

    /// XP needed to reach each level; level 1 starts at 0.
    static let thresholds = [0, 100, 250, 500, 850, 1300, 1900, 2650, 3600, 4800, 6300, 8100, 10300, 13000, 16500]

    init(saves: [SaveEvent], monthsOnPlan: Int = 0, goalsSet: Int = 0, goalsDone: Int = 0,
         currency: String = "USD", now: Date = .now, calendar: Calendar = .current) {
        self.currency = currency
        unit = Self.unit(for: currency)
        let real = saves.filter { $0.amount > 0 }
        total = real.reduce(0) { $0 + $1.amount }
        biggest = real.map(\.amount).max() ?? 0
        saveCount = real.count
        skips = real.filter(\.skipped).count
        self.monthsOnPlan = monthsOnPlan
        self.goalsSet = goalsSet
        self.goalsDone = goalsDone

        func weekStart(_ d: Date) -> Date { calendar.dateInterval(of: .weekOfYear, for: d)?.start ?? d }
        let weeks = Set(real.map { weekStart($0.date) })
        weeksWithSaves = weeks.count

        let thisWeek = weekStart(now)
        savedThisWeek = weeks.contains(thisWeek)
        var cursor = savedThisWeek ? thisWeek : (calendar.date(byAdding: .weekOfYear, value: -1, to: thisWeek) ?? thisWeek)
        var run = 0
        while weeks.contains(cursor) {
            run += 1
            cursor = calendar.date(byAdding: .weekOfYear, value: -1, to: cursor) ?? cursor
        }
        streak = run

        var best = 0, current = 0
        var previous: Date?
        for week in weeks.sorted() {
            if let previous, calendar.date(byAdding: .weekOfYear, value: 1, to: previous) == week {
                current += 1
            } else {
                current = 1
            }
            best = max(best, current)
            previous = week
        }
        bestStreak = best

        xp = Int((total / unit).rounded(.down)) + weeksWithSaves * Self.xpPerWeek
            + monthsOnPlan * Self.xpPerMonthOnPlan + goalsDone * Self.xpPerGoal
    }

    // MARK: Levels

    static func level(for xp: Int) -> Int {
        if let last = thresholds.last, xp >= last {
            return thresholds.count + (xp - last) / 4000
        }
        return (thresholds.lastIndex { xp >= $0 } ?? 0) + 1
    }

    static func floor(of level: Int) -> Int {
        level <= thresholds.count ? thresholds[level - 1] : thresholds.last! + (level - thresholds.count) * 4000
    }

    var level: Int { Self.level(for: xp) }
    var levelFloor: Int { Self.floor(of: level) }
    var nextLevelAt: Int { Self.floor(of: level + 1) }
    var xpToNext: Int { nextLevelAt - xp }
    var levelProgress: Double { Double(xp - levelFloor) / Double(max(nextLevelAt - levelFloor, 1)) }

    /// XP one more save of `amount` would add (including a new week, if this week has none yet).
    func xpFor(save amount: Double) -> Int {
        Int((max(amount, 0) / unit).rounded(.down)) + (savedThisWeek ? 0 : Self.xpPerWeek)
    }

    // MARK: Badges

    var badges: [Badge] {
        let t = total, lv = Double(level), u = unit
        func cash(_ x: Double) -> String { (x * u).formatted(.currency(code: currency).precision(.fractionLength(0))) }
        return [
            Badge(id: "first", title: "First save", detail: "Put money in savings once", symbol: "leaf", value: Double(saveCount), target: 1),
            Badge(id: "100", title: "\(cash(100)) saved", detail: "Save \(cash(100)) in total", symbol: "dollarsign.circle", value: t, target: 100 * u),
            Badge(id: "1k", title: "1k club", detail: "Save \(cash(1000)) in total", symbol: "banknote", value: t, target: 1000 * u),
            Badge(id: "5k", title: "5k club", detail: "Save \(cash(5000)) in total", symbol: "building.columns", value: t, target: 5000 * u),
            Badge(id: "10k", title: "10k club", detail: "Save \(cash(10000)) in total", symbol: "crown", value: t, target: 10000 * u),
            Badge(id: "big", title: "Big drop", detail: "Save \(cash(500)) in one go", symbol: "arrow.down.circle", value: biggest, target: 500 * u),
            Badge(id: "s4", title: "On a roll", detail: "Save 4 weeks in a row", symbol: "flame", value: Double(bestStreak), target: 4),
            Badge(id: "s12", title: "Habit formed", detail: "Save 12 weeks in a row", symbol: "flame.fill", value: Double(bestStreak), target: 12),
            Badge(id: "s26", title: "Half a year", detail: "Save 26 weeks in a row", symbol: "calendar", value: Double(bestStreak), target: 26),
            Badge(id: "goal", title: "Dreamer", detail: "Set a savings goal", symbol: "target", value: Double(goalsSet), target: 1),
            Badge(id: "goal1", title: "Goal getter", detail: "Reach a goal", symbol: "flag.checkered", value: Double(goalsDone), target: 1),
            Badge(id: "goal3", title: "Hat trick", detail: "Reach 3 goals", symbol: "trophy", value: Double(goalsDone), target: 3),
            Badge(id: "plan1", title: "On plan", detail: "Finish a month within plan", symbol: "checkmark.seal", value: Double(monthsOnPlan), target: 1),
            Badge(id: "plan6", title: "Steady hands", detail: "Finish 6 months within plan", symbol: "shield", value: Double(monthsOnPlan), target: 6),
            Badge(id: "skip3", title: "Willpower", detail: "Skip 3 buys and save the money instead", symbol: "hand.raised", value: Double(skips), target: 3),
            Badge(id: "lv5", title: "Level 5", detail: "Reach level 5", symbol: "star", value: lv, target: 5),
            Badge(id: "lv10", title: "Level 10", detail: "Reach level 10", symbol: "star.circle", value: lv, target: 10),
        ]
    }

    var earnedBadges: [Badge] { badges.filter(\.earned) }

    /// The locked badge closest to being earned.
    var nextBadge: Badge? { badges.filter { !$0.earned }.max { $0.progress < $1.progress } }
}
