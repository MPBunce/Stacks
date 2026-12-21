import Foundation
import UserNotifications

/// Optional heads-ups when a budget reaches 80% and when it goes over. Each fires once per budget per month.
enum BudgetAlerts {
    static let enabledKey = "budgetAlerts"
    static var isEnabled: Bool { UserDefaults.standard.bool(forKey: enabledKey) }

    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    @MainActor
    static func check(_ budgets: [Budget], now: Date = .now) {
        guard isEnabled else { return }
        let defaults = UserDefaults.standard
        let month = now.formatted(.dateTime.year().month(.twoDigits))
        let monthName = now.formatted(.dateTime.month(.wide))
        for budget in budgets where !budget.category.isSavings && budget.limit > 0 {
            let spent = budget.spent(in: now)
            let fraction = spent / budget.limit
            let level = fraction > 1 ? 100 : (fraction >= 0.8 ? 80 : 0)
            guard level > 0 else { continue }
            let base = "alert.\(Int(budget.createdAt.timeIntervalSince1970)).\(month)."
            guard !defaults.bool(forKey: base + "\(level)") else { continue }
            // Going straight past 100% skips the 80% alert too.
            defaults.set(true, forKey: base + "80")
            if level == 100 { defaults.set(true, forKey: base + "100") }

            let content = UNMutableNotificationContent()
            if level == 100 {
                content.title = "\(budget.name) is over budget"
                content.body = "Over by \((spent - budget.limit).money) this month. Your tower crumbled."
            } else {
                content.title = "\(budget.name) is at \(Int((fraction * 100).rounded()))%"
                content.body = "\((budget.limit - spent).money) left for the rest of \(monthName). Your tower is wobbling."
            }
            content.sound = .default
            let request = UNNotificationRequest(identifier: base + "\(level)", content: content, trigger: nil)
            UNUserNotificationCenter.current().add(request)
        }
    }
}
