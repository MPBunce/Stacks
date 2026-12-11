import Foundation

/// A sticker for the collection. Unlocked in order as you make progress; nothing extra is stored.
struct Collectible: Identifiable, Equatable {
    enum Rarity: String { case common = "Common", rare = "Rare", epic = "Epic", legendary = "Legendary" }

    let id: String
    let emoji: String
    let name: String
    let rarity: Rarity

    static let all: [Collectible] = [
        .init(id: "toast", emoji: "🍞", name: "Toast", rarity: .common),
        .init(id: "coin", emoji: "🪙", name: "Lucky coin", rarity: .common),
        .init(id: "seed", emoji: "🌱", name: "Sprout", rarity: .common),
        .init(id: "croissant", emoji: "🥐", name: "Croissant", rarity: .common),
        .init(id: "piggy", emoji: "🐷", name: "Piggy", rarity: .common),
        .init(id: "clover", emoji: "🍀", name: "Clover", rarity: .common),
        .init(id: "bagel", emoji: "🥯", name: "Bagel", rarity: .common),
        .init(id: "snail", emoji: "🐌", name: "Slow & steady", rarity: .common),
        .init(id: "baguette", emoji: "🥖", name: "Baguette", rarity: .rare),
        .init(id: "cactus", emoji: "🌵", name: "Cactus", rarity: .rare),
        .init(id: "donut", emoji: "🍩", name: "Donut", rarity: .rare),
        .init(id: "bag", emoji: "💰", name: "Money bag", rarity: .rare),
        .init(id: "sunflower", emoji: "🌻", name: "Sunflower", rarity: .rare),
        .init(id: "owl", emoji: "🦉", name: "Wise owl", rarity: .rare),
        .init(id: "cupcake", emoji: "🧁", name: "Cupcake", rarity: .epic),
        .init(id: "rocket", emoji: "🚀", name: "Rocket", rarity: .epic),
        .init(id: "magnet", emoji: "🧲", name: "Money magnet", rarity: .epic),
        .init(id: "rainbow", emoji: "🌈", name: "Rainbow", rarity: .epic),
        .init(id: "ball", emoji: "🔮", name: "Crystal ball", rarity: .epic),
        .init(id: "gem", emoji: "💎", name: "Diamond", rarity: .legendary),
        .init(id: "unicorn", emoji: "🦄", name: "Unicorn", rarity: .legendary),
        .init(id: "dragon", emoji: "🐉", name: "Dragon hoard", rarity: .legendary),
        .init(id: "crown", emoji: "👑", name: "Crown", rarity: .legendary),
        .init(id: "trophy", emoji: "🏆", name: "Hall of fame", rarity: .legendary),
    ]
}

extension SaveGame {
    /// One sticker per finished month on plan, goal reached, 2 badges and 3 levels.
    var collectionPoints: Int {
        monthsOnPlan + goalsDone + earnedBadges.count / 2 + (level - 1) / 3
    }

    var unlockedCollectibles: [Collectible] {
        Array(Collectible.all.prefix(min(collectionPoints, Collectible.all.count)))
    }

    static let collectionRules = "You unlock a sticker for each month you finish on plan, each goal you reach, every 2 badges and every 3 levels."
}
