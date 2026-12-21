import SwiftUI

/// What a share card shows.
enum ShareCard {
    case progress(SaveGame, sticker: Collectible?)
    case reward(Reward)
    case goal(SavingsGoal)

    var title: String {
        switch self {
        case .progress: "My savings progress"
        case .reward(let r): r.leveledUp ? "I hit level \(r.level)" : "New unlock"
        case .goal(let g): g.isDone ? (g.isDebt ? "I paid off \(g.name)" : "I reached \(g.name)") : g.name
        }
    }
}

/// The image itself: 4:5, drawn in the current style. Amounts only appear if the user turns them on.
struct ShareCardView: View {
    let card: ShareCard
    let showAmounts: Bool

    var body: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 0)
            content
            Spacer(minLength: 0)
            Text("Made with Stacks").font(Look.font(12, weight: .medium)).foregroundStyle(Look.dim)
        }
        .padding(28)
        .frame(width: 360, height: 450)
        .background(StyleBackground())
        .textCase(Look.style.textCase)
        .fontDesign(Look.style.fontDesign)
    }

    @ViewBuilder private var content: some View {
        switch card {
        case let .progress(game, sticker):
            ZStack(alignment: .topTrailing) {
                VaultArt(level: game.level, progress: game.levelProgress, goals: []).frame(height: 130)
                if let sticker { Text(sticker.emoji).font(.system(size: 40)) }
            }
            big("Level \(game.level)")
            StatusPill(text: Look.style.levelTitle(game.level), color: Look.accentDark)
            if game.streak > 0 { line("flame.fill", "\(game.streak)-week save streak") }
            line("rosette", "\(game.earnedBadges.count) badges · \(game.unlockedCollectibles.count) stickers")
            if showAmounts { line("banknote", "\(game.total.money) saved") }
        case .reward(let r):
            VaultArt(level: r.level, progress: 1, goals: []).frame(height: 130)
            if r.leveledUp {
                big("Level \(r.level)")
                StatusPill(text: Look.style.levelTitle(r.level), color: Look.accentDark)
            } else if let goal = r.goalDone {
                big(goal)
            }
            ForEach(r.newBadges) { line($0.symbol, $0.title) }
            ForEach(r.newCollectibles) { s in Text("\(s.emoji) \(s.name)").font(Look.font(18)).foregroundStyle(Look.ink) }
        case .goal(let g):
            Image(systemName: g.isDone ? "checkmark.seal.fill" : g.symbol)
                .font(.system(size: 56, weight: .semibold)).foregroundStyle(g.isDone ? Look.good : Look.accentOnBg)
            big(g.isDone ? g.doneText : g.name)
            if g.isDone { Text(g.name).font(Look.font(20)).foregroundStyle(Look.ink) }
            ProgressBar(progress: min(g.progress, 1), neutral: true, height: 14).frame(width: 240)
            line("chart.bar.fill", "\(Int((min(g.progress, 1) * 100).rounded()))% \(g.progressNoun)")
            if showAmounts { line("banknote", "\(g.saved.money) of \(g.target.money)") }
        }
    }

    private func big(_ text: String) -> some View {
        Text(text).font(Look.font(36)).foregroundStyle(Look.heading)
            .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.5)
    }

    private func line(_ symbol: String, _ text: String) -> some View {
        Label(text, systemImage: symbol).font(Look.font(15)).foregroundStyle(Look.ink)
    }
}

/// "Share" button that opens a preview with the amounts toggle and the system share sheet.
struct ShareButton: View {
    let card: ShareCard
    @State private var showing = false

    var body: some View {
        Button { showing = true } label: {
            Label("Share", systemImage: "square.and.arrow.up").font(Look.font(13)).foregroundStyle(Look.accentOnBg)
        }
        .sheet(isPresented: $showing) {
            ShareSheet(card: card).presentationDetents([.large]).presentationBackground { StyleBackground() }.styled()
        }
    }
}

private struct ShareSheet: View {
    let card: ShareCard
    @Environment(\.colorScheme) private var scheme
    @State private var showAmounts = false

    private var image: Image {
        let renderer = ImageRenderer(content: ShareCardView(card: card, showAmounts: showAmounts)
            .environment(\.colorScheme, scheme))
        renderer.scale = 3   // 1080 × 1350
        return renderer.uiImage.map { Image(uiImage: $0) } ?? Image(systemName: "photo")
    }

    var body: some View {
        let img = image
        ScrollView {
            VStack(spacing: 16) {
                TitleText(text: "Share", size: 26)
                img.resizable().scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Look.edge.opacity(0.8), lineWidth: 2))
                    .shadow(color: .black.opacity(0.25), radius: 12, y: 6)
                    .frame(maxWidth: 300)
                    .accessibilityLabel(card.title)
                Toggle(isOn: $showAmounts) {
                    Text("Show amounts").font(Look.font(14)).foregroundStyle(Look.ink)
                }
                .tint(Look.good)
                ShareLink(item: img, preview: SharePreview(card.title, image: img)) {
                    Text("Share image").frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButtonStyle())
            }
            .padding(16)
        }
    }
}
