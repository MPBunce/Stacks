import SwiftUI

/// What one save earned.
struct Reward: Identifiable {
    let id = UUID()
    let xp: Int
    let level: Int
    let leveledUp: Bool
    let newBadges: [Badge]
    var newCollectibles: [Collectible] = []
    let goalDone: String?
    let streak: Int
    let streakGrew: Bool

    var isBig: Bool { leveledUp || !newBadges.isEmpty || !newCollectibles.isEmpty || goalDone != nil }
}

/// Hands out rewards after a save: a quick banner for small wins, a sheet for level-ups, badges and goals.
@Observable
final class RewardCenter {
    static let shared = RewardCenter()

    var banner: Reward?
    var levelUp: Reward?
    private var token = 0

    /// Highest level and badges ever celebrated. XP can drop when a save is deleted, and
    /// earning the same level or badge back again shouldn't replay the big moment.
    private static let bestLevelKey = "bestLevel"
    private static let celebratedKey = "celebratedBadges"
    private static let stickersKey = "bestStickerCount"

    func award(before: SaveGame, after: SaveGame, goalDone: String?, defaults: UserDefaults = .standard) {
        let bestLevel = max(defaults.integer(forKey: Self.bestLevelKey), before.level)
        var celebrated = Set(defaults.stringArray(forKey: Self.celebratedKey) ?? [])
        celebrated.formUnion(before.earnedBadges.map(\.id))
        let newBadges = after.earnedBadges.filter { !celebrated.contains($0.id) }
        let stickersSeen = max(defaults.integer(forKey: Self.stickersKey), before.unlockedCollectibles.count)
        let newStickers = Array(after.unlockedCollectibles.dropFirst(stickersSeen))
        defaults.set(max(stickersSeen, after.unlockedCollectibles.count), forKey: Self.stickersKey)

        defaults.set(max(bestLevel, after.level), forKey: Self.bestLevelKey)
        defaults.set(Array(celebrated.union(after.earnedBadges.map(\.id))).sorted(), forKey: Self.celebratedKey)

        let reward = Reward(xp: after.xp - before.xp, level: after.level, leveledUp: after.level > bestLevel,
                            newBadges: newBadges, newCollectibles: newStickers, goalDone: goalDone,
                            streak: after.streak, streakGrew: after.streak > before.streak)
        guard reward.xp > 0 || reward.isBig else { return }
        if reward.isBig {
            // Let the add sheet finish closing first.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { self.levelUp = reward }
        }
        AccessibilityNotification.Announcement(
            reward.leveledUp ? "Level \(reward.level)! Plus \(reward.xp) XP" : "Plus \(reward.xp) XP").post()
        withAnimation { banner = reward }
        token += 1
        let current = token
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in
            guard let self, self.token == current else { return }
            withAnimation { self.banner = nil }
        }
    }
}

/// "+75 XP · 4-week streak" shown at the bottom after a save.
struct RewardBanner: View {
    private var center = RewardCenter.shared

    var body: some View {
        content.accessibilityElement(children: .combine)
    }

    @ViewBuilder private var content: some View {
        if let r = center.banner {
            HStack(spacing: 10) {
                Image(systemName: r.streakGrew ? "flame.fill" : "sparkles")
                    .foregroundStyle(Look.style == .pixel ? Look.accent : Look.onAccent)
                Text("+\(r.xp) XP").font(Look.font(14))
                Text(r.streakGrew ? "· \(r.streak)-week streak" : "· level \(r.level)")
                    .font(Look.font(13, weight: .medium))
                Spacer()
            }
            .foregroundStyle(Look.style == .pixel ? Look.panel : Look.onAccent)
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(Look.style == .pixel ? Look.edge : Look.accent,
                        in: RoundedRectangle(cornerRadius: Look.style.radius, style: .continuous))
            .padding(.horizontal, 16).padding(.vertical, 8)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .onTapGesture { withAnimation { center.banner = nil } }
        }
    }
}

/// The big moment: a new level, new badges or a finished goal.
struct LevelUpView: View {
    let reward: Reward
    @Environment(\.dismiss) private var dismiss
    @State private var shown = false

    var body: some View {
        let s = Look.style
        ScrollView {
            VStack(spacing: 16) {
                VaultArt(level: reward.level, progress: 1, goals: [])
                    .frame(height: 120)
                    .scaleEffect(shown ? 1 : 0.6)
                    .opacity(shown ? 1 : 0)
                if reward.leveledUp {
                    Text("Level up").font(Look.font(14, weight: .medium)).foregroundStyle(Look.dim)
                    Text("Level \(reward.level)").font(Look.font(40)).foregroundStyle(Look.heading)
                    StatusPill(text: s.levelTitle(reward.level), color: Look.accentDark)
                } else if let goal = reward.goalDone {
                    Text("Goal reached").font(Look.font(14, weight: .medium)).foregroundStyle(Look.dim)
                    Text(goal).font(Look.font(32)).foregroundStyle(Look.heading).multilineTextAlignment(.center)
                } else if !reward.newBadges.isEmpty {
                    Text("New badge").font(Look.font(28)).foregroundStyle(Look.heading)
                } else {
                    Text("New sticker").font(Look.font(28)).foregroundStyle(Look.heading)
                }
                if let goal = reward.goalDone, reward.leveledUp {
                    row("flag.checkered", "Goal reached", goal)
                }
                ForEach(reward.newBadges) { badge in
                    row(badge.symbol, "New badge", badge.title)
                }
                ForEach(reward.newCollectibles) { sticker in
                    row("sparkles.rectangle.stack", "New sticker", "\(sticker.emoji) \(sticker.name)")
                }
                row("sparkles", "This save", "+\(reward.xp) XP")
                Button("Nice") { dismiss() }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, 6)
                ShareButton(card: .reward(reward))
            }
            .padding(24)
        }
        .sensoryFeedback(.success, trigger: shown)
        .onAppear { withAnimation(.spring(response: 0.45, dampingFraction: 0.55)) { shown = true } }
    }

    private func row(_ symbol: String, _ label: String, _ value: String) -> some View {
        HStack {
            Image(systemName: symbol).foregroundStyle(Look.accentOnBg).iconSlot(24)
            Text(label).font(Look.font(13, weight: .medium)).foregroundStyle(Look.dim)
            Spacer()
            Text(value).font(Look.font(14)).foregroundStyle(Look.ink)
        }
        .card()
    }
}
