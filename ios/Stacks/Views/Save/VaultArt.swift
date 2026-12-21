import SwiftUI

/// The picture at the top of the Save tab. Each style draws savings its own way; it grows with level and progress.
struct VaultArt: View {
    let level: Int
    /// Progress through the current level, 0...1.
    let progress: Double
    /// Goal names and progress, for styles that draw one thing per goal.
    let goals: [(name: String, progress: Double)]

    private var p: Double { min(max(progress, 0), 1) }

    var body: some View {
        content.accessibilityHidden(true)   // decoration; the amounts beside it are read out
    }

    @ViewBuilder private var content: some View {
        switch Look.style.vault {
        case .coins: coins
        case .columns: columns
        case .loaf: loaf
        case .ledger: ledger
        case .receipt: receipt
        case .ascii: ascii
        case .plants: plants
        case .chips: chips
        case .stickers: stickers
        }
    }

    /// Stack heights for three piles, growing with level.
    private var piles: [Int] {
        let total = min(level + 2, 14)
        return [max(total / 3, 1), max(total - total / 3 - total / 4, 1), max(total / 4, 1)]
    }

    // MARK: Pixel coins

    private var coins: some View {
        HStack(alignment: .bottom, spacing: 6) {
            ForEach(Array(piles.enumerated()), id: \.offset) { _, n in
                VStack(spacing: -22) {
                    ForEach(0..<n, id: \.self) { i in
                        PixelSprite(rows: Sprites.coin, palette: Sprites.gold)
                            .frame(width: 52)
                            .zIndex(Double(n - i))
                    }
                }
            }
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
    }

    // MARK: Columns (Clean, Playful, Brutalist)

    private var columns: some View {
        let s = Look.style
        let heights: [Double] = [0.35, 0.55, 0.75, 0.95].map { min($0 * (0.6 + Double(min(level, 10)) * 0.04), 1) }
        return HStack(alignment: .bottom, spacing: 8) {
            ForEach(Array(heights.enumerated()), id: \.offset) { i, h in
                column(fill: i < 2 ? Look.accent.opacity(0.55) : Look.accent, height: h)
            }
            RoundedRectangle(cornerRadius: s == .brutalist ? 0 : 6)
                .strokeBorder(Look.accent, style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
                .frame(width: 34)
                .frame(height: 120 * max(p, 0.12))
        }
        .frame(height: 120, alignment: .bottom)
    }

    private func column(fill: Color, height: Double) -> some View {
        let s = Look.style
        return RoundedRectangle(cornerRadius: s == .brutalist ? 0 : 6)
            .fill(fill)
            .overlay(s == .brutalist ? RoundedRectangle(cornerRadius: 0).strokeBorder(Color.black, lineWidth: 3) : nil)
            .frame(width: 34, height: 120 * height)
    }

    // MARK: Bakery loaf

    private var loaf: some View {
        let rise = 0.45 + 0.55 * p
        return VStack(spacing: 0) {
            HStack(spacing: 10) {
                ForEach(0..<3, id: \.self) { i in
                    Capsule().fill(Look.dim.opacity(0.35)).frame(width: 3, height: 16)
                        .offset(y: i == 1 ? -4 : 0)
                }
            }
            .opacity(p > 0.3 ? 1 : 0)
            ZStack {
                UnevenRoundedRectangle(topLeadingRadius: 70, bottomLeadingRadius: 12, bottomTrailingRadius: 12, topTrailingRadius: 70)
                    .fill(Look.extra1)
                UnevenRoundedRectangle(topLeadingRadius: 70, bottomLeadingRadius: 12, bottomTrailingRadius: 12, topTrailingRadius: 70)
                    .strokeBorder(Look.accent, lineWidth: 4)
                HStack(spacing: 18) {
                    ForEach(0..<3, id: \.self) { _ in
                        Capsule().fill(Look.accent.opacity(0.55)).frame(width: 5, height: 26).rotationEffect(.degrees(30))
                    }
                }
                .offset(y: -6)
            }
            .frame(width: 170, height: 96 * rise)
            Rectangle().fill(Look.panelDim).frame(width: 210, height: 8)
        }
        .frame(height: 130, alignment: .bottom)
    }

    // MARK: Ledger stamp

    private var ledger: some View {
        VStack(spacing: 6) {
            Text("Account No. \(String(format: "%03d", level))")
                .font(Look.font(13, weight: .regular)).italic()
                .foregroundStyle(Look.dim)
            Text(Look.style.levelTitle(level))
                .font(Look.font(15))
                .foregroundStyle(Look.extra1)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .overlay(Rectangle().strokeBorder(Look.extra1, lineWidth: 2.5))
                .rotationEffect(.degrees(-6))
        }
        .frame(height: 90)
    }

    // MARK: Receipt strip

    private var receipt: some View {
        VStack(spacing: 4) {
            Text("Member level \(level)").font(Look.font(12))
            Text(String(repeating: "*", count: 18)).font(Look.font(10, weight: .regular))
            HStack(spacing: 1.5) {
                ForEach(0..<34, id: \.self) { i in
                    Rectangle().fill(Look.ink).frame(width: [1, 2, 1, 3][i % 4], height: 26)
                }
            }
        }
        .foregroundStyle(Look.ink)
        .padding(12)
        .background(Look.panel)
    }

    // MARK: Terminal

    private var ascii: some View {
        let cells = 16, filled = Int((p * Double(cells)).rounded())
        return VStack(alignment: .leading, spacing: 3) {
            Text("$ whoami").foregroundStyle(Look.dim)
            Text("\(Look.style.levelTitle(level)) (lvl \(String(format: "%02d", level)))")
            Text("xp [" + String(repeating: "#", count: filled) + String(repeating: ".", count: cells - filled) + "]")
        }
        .font(.system(size: 14, weight: .medium, design: .monospaced))
        .foregroundStyle(Look.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Garden

    private var plants: some View {
        let shown = goals.isEmpty ? [(name: "", progress: p)] : Array(goals.prefix(4))
        return HStack(alignment: .bottom, spacing: 18) {
            ForEach(Array(shown.enumerated()), id: \.offset) { _, g in
                let gp = min(max(g.progress, 0), 1)
                Image(systemName: gp >= 1 ? "tree.fill" : (gp > 0.3 ? "camera.macro" : "leaf.fill"))
                    .font(.system(size: 44 + 56 * gp))
                    .foregroundStyle(gp >= 1 ? Look.accent : Look.extra2)
            }
        }
        .frame(height: 130, alignment: .bottom)
        .frame(maxWidth: .infinity)
        .padding(.bottom, 10)
        .background(alignment: .bottom) { Capsule().fill(Look.panelDim).frame(height: 12) }
    }

    // MARK: High roller chips

    private var chips: some View {
        let colors = [Look.extra1, Look.extra2, Color.black]
        return HStack(alignment: .bottom, spacing: 10) {
            ForEach(Array(piles.enumerated()), id: \.offset) { i, n in
                VStack(spacing: -12) {
                    ForEach(0..<n, id: \.self) { _ in
                        Ellipse()
                            .fill(colors[i % 3])
                            .overlay(Ellipse().strokeBorder(i == 2 ? Look.accent : .white, style: StrokeStyle(lineWidth: 2, dash: [5, 4])))
                            .frame(width: 58, height: 20)
                    }
                }
            }
        }
        .frame(height: 130, alignment: .bottom)
    }

    // MARK: Y2K stickers

    private var stickers: some View {
        let items: [(String, Color, Double)] = [("lv \(level)", Look.accent, -8), ("✦ " + Look.style.levelTitle(level).lowercased(), Look.extra1, 5),
                                                ("\(Int(p * 100))% to next", Look.extra2, -3)]
        return VStack(spacing: 8) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                Text(item.0)
                    .font(Look.font(15))
                    .foregroundStyle(Look.ink)
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .background(item.1, in: Capsule())
                    .overlay(Capsule().strokeBorder(Look.edge, lineWidth: 2))
                    .rotationEffect(.degrees(item.2))
            }
        }
        .frame(height: 130)
    }
}
