import SwiftUI

/// One badge: earned ones in color, locked ones greyed out with progress.
struct BadgeTile: View {
    let badge: Badge

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: badge.earned ? badge.symbol : "lock.fill")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(badge.earned ? Look.accentOnBg : Look.dim.opacity(0.6))
                .frame(height: 28)
            Text(badge.title)
                .font(Look.font(11))
                .foregroundStyle(badge.earned ? Look.ink : Look.dim)
                .lineLimit(1).minimumScaleFactor(0.7)
            if !badge.earned {
                ProgressBar(progress: badge.progress, color: Look.dim, height: 4)
            }
        }
        .frame(maxWidth: .infinity)
        .card(fill: badge.earned ? nil : Look.panelDim.opacity(0.5))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(badge.title), \(badge.earned ? "earned" : "locked"). \(badge.detail)")
    }
}

/// Every badge, with what it takes to earn the locked ones.
struct BadgesView: View {
    let game: SaveGame

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                BackButton()
                TitleText(text: "Badges", size: 26)
                Text("\(game.earnedBadges.count) of \(game.badges.count) earned")
                    .font(Look.font(13, weight: .medium)).foregroundStyle(Look.dim).sentence()
                ForEach(game.badges) { badge in
                    HStack(spacing: 12) {
                        Image(systemName: badge.earned ? badge.symbol : "lock.fill")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(badge.earned ? Look.accentOnBg : Look.dim)
                            .frame(width: 32)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(badge.title).font(Look.font(14)).foregroundStyle(Look.ink)
                            Text(badge.detail).font(Look.font(12, weight: .medium)).foregroundStyle(Look.dim)
                            if !badge.earned { ProgressBar(progress: badge.progress, color: Look.accent, height: 6) }
                        }
                        Spacer()
                        if badge.earned { Image(systemName: "checkmark.circle.fill").foregroundStyle(Look.good) }
                    }
                    .card()
                }
            }
            .padding(16)
        }
        .background(StyleBackground())
        .toolbar(.hidden, for: .navigationBar)
    }
}

/// "‹ Back" for pushed screens (the navigation bar is hidden app-wide).
struct BackButton: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        Button { dismiss() } label: {
            HStack(spacing: 6) {
                Image(systemName: "chevron.left").font(.system(size: 13, weight: .bold))
                Text("Back").font(Look.font(13))
            }
            .foregroundStyle(Look.accentOnBg)
        }
        .buttonStyle(.plain)
    }
}
