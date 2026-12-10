import SwiftUI
import WidgetKit

/// A compact version of the coin tower: mascot on a few coins, or ash when crumbled.
struct MiniTower: View {
    let snapshot: WidgetSnapshot
    var maxCoins = 3
    var mascotWidth: CGFloat = 58

    var body: some View {
        let mascot = Mascot.current
        if snapshot.isOver {
            VStack(spacing: -8) {
                PixelSprite(rows: mascot.rows(.crumbled), palette: Sprites.ash)
                    .frame(width: mascotWidth * 0.9)
                    .rotationEffect(.degrees(-14))
                    .offset(x: 10)
                HStack(spacing: -6) {
                    PixelSprite(rows: Sprites.coin, palette: Sprites.ash).frame(width: 26).rotationEffect(.degrees(12))
                    PixelSprite(rows: Sprites.coin, palette: Sprites.ash).frame(width: 32)
                    PixelSprite(rows: Sprites.coin, palette: Sprites.ash).frame(width: 22).rotationEffect(.degrees(-20)).offset(y: 4)
                }
            }
        } else {
            let worried = snapshot.mood == .worried
            let n = min(snapshot.coins, maxCoins)
            VStack(spacing: -mascotWidth * 0.3) {
                PixelSprite(rows: mascot.rows(worried ? .worried : .happy), palette: mascot.palette())
                    .frame(width: mascotWidth)
                    .rotationEffect(.degrees(worried ? 5 : 0))
                    .zIndex(Double(n + 1))
                ForEach(0..<n, id: \.self) { i in
                    PixelSprite(rows: Sprites.coin, palette: Sprites.gold)
                        .frame(width: mascotWidth * 1.1)
                        .zIndex(Double(n - i))
                }
            }
        }
    }
}

/// Small widget for styles without the mascot: status, what's left, a bar, and the save streak.
struct VaultSmall: View {
    let s: WidgetSnapshot
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            StatusChip(text: s.statusText, color: s.statusColor)
            Spacer(minLength: 0)
            Text(s.isOver ? "Over by" : "Left to spend").font(Look.font(11, weight: .medium)).foregroundStyle(Look.dim)
            Text(abs(s.remaining).shortMoney)
                .font(Look.font(26))
                .foregroundStyle(s.isOver ? Look.bad : Look.heading)
                .minimumScaleFactor(0.5).lineLimit(1)
            ProgressBar(progress: s.fraction, height: 7)
            StreakLine(s: s)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Medium widget's left side for styles without the mascot.
struct VaultColumn: View {
    let s: WidgetSnapshot
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            StatusChip(text: s.statusText, color: s.statusColor)
            Spacer(minLength: 0)
            Image(systemName: (s.streak ?? 0) > 0 ? "flame.fill" : "flame")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle((s.streak ?? 0) > 0 ? Look.warn : Look.dim)
            Text("\(s.streak ?? 0)-wk streak").font(Look.font(12)).foregroundStyle(Look.ink).lineLimit(1).minimumScaleFactor(0.7)
            Text("Lv \(s.level ?? 1) · \((s.totalSaved ?? 0).shortMoney)")
                .font(Look.font(10, weight: .medium)).foregroundStyle(Look.dim).lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct StreakLine: View {
    let s: WidgetSnapshot
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "flame.fill").foregroundStyle((s.streak ?? 0) > 0 ? Look.warn : Look.dim)
            Text("\(s.streak ?? 0) wk · Lv \(s.level ?? 1)")
        }
        .font(Look.font(10, weight: .medium))
        .foregroundStyle(Look.dim)
        .lineLimit(1)
    }
}

