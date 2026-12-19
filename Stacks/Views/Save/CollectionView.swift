import SwiftUI

/// Every sticker: unlocked ones can be pinned to the vault, locked ones show as mystery tiles.
struct CollectionView: View {
    static let stickerKey = "pinnedSticker"
    let game: SaveGame
    @AppStorage(stickerKey) private var pinned = ""

    var body: some View {
        let unlocked = Set(game.unlockedCollectibles.map(\.id))
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                BackButton()
                TitleText(text: "Stickers", size: 26)
                Text("\(unlocked.count) of \(Collectible.all.count) collected. Tap one to pin it to your vault.")
                    .font(Look.font(13, weight: .medium)).foregroundStyle(Look.dim).sentence()
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                    ForEach(Collectible.all) { c in tile(c, open: unlocked.contains(c.id)) }
                }
                Text(SaveGame.collectionRules)
                    .font(Look.font(12, weight: .medium)).foregroundStyle(Look.dim)
                    .card()
            }
            .padding(16)
        }
        .background(StyleBackground())
        .toolbar(.hidden, for: .navigationBar)
    }

    private func tile(_ c: Collectible, open: Bool) -> some View {
        Button {
            guard open else { return }
            pinned = pinned == c.id ? "" : c.id
        } label: {
            VStack(spacing: 6) {
                Text(open ? c.emoji : "❔").font(.system(size: 34)).opacity(open ? 1 : 0.35)
                Text(open ? c.name : "Locked").font(Look.font(11)).foregroundStyle(open ? Look.ink : Look.dim)
                    .lineLimit(1).minimumScaleFactor(0.7)
                Text(c.rarity.rawValue).font(Look.font(9, weight: .medium)).foregroundStyle(rarityColor(c.rarity))
            }
            .frame(maxWidth: .infinity)
            .card(fill: open ? nil : Look.panelDim.opacity(0.5), border: pinned == c.id ? Look.accent : nil)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(open ? "\(c.name), \(c.rarity.rawValue)\(pinned == c.id ? ", pinned" : "")" : "Locked sticker")
    }

    private func rarityColor(_ r: Collectible.Rarity) -> Color {
        switch r {
        case .common: Look.dim
        case .rare: Look.good
        case .epic: Look.accentOnBg
        case .legendary: Look.warn
        }
    }
}
