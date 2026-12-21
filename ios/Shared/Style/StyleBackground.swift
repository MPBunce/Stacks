import SwiftUI

/// Pixel style backdrop: grass, neon grid, checker, clouds, sunset, bubbles or dither, scattered deterministically.
private struct PixelDecor: View {

    var body: some View {
        let theme = Theme.current
        let pal = theme.palette
        return Canvas { ctx, size in
            let full = CGRect(origin: .zero, size: size)
            if let bottom = pal.bgBottom {
                ctx.fill(Path(full), with: .linearGradient(Gradient(colors: [pal.bg, bottom]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            } else {
                ctx.fill(Path(full), with: .color(pal.bg))
            }
            var seed: UInt64 = 7
            func next() -> CGFloat {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                return CGFloat((seed >> 33) % 10_000) / 10_000
            }
            func snap(_ v: CGFloat) -> CGFloat { (v / 4).rounded(.down) * 4 }
            func px(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ c: Color) {
                ctx.fill(Path(CGRect(x: x, y: y, width: w, height: h)), with: .color(c))
            }

            switch pal.decor {
            case .grass:
                for _ in 0..<90 {
                    let x = snap(next() * size.width), y = snap(next() * size.height)
                    px(x, y + 4, 4, 4, pal.bgDark); px(x + 8, y + 4, 4, 4, pal.bgDark)
                    px(x + 4, y, 4, 8, pal.bgDark); px(x + 4, y, 4, 4, pal.bgLight)
                }
                let petals: [Color] = [.white, Color(red: 1, green: 0.6, blue: 0.7), Color(red: 0.7, green: 0.8, blue: 1)]
                for i in 0..<16 {
                    let x = snap(next() * size.width), y = snap(next() * size.height)
                    let c = petals[i % petals.count]
                    px(x + 4, y, 4, 4, c); px(x, y + 4, 4, 4, c); px(x + 8, y + 4, 4, 4, c)
                    px(x + 4, y + 8, 4, 4, c); px(x + 4, y + 4, 4, 4, pal.accent)
                }
            case .grid:
                var x: CGFloat = 0
                while x < size.width { px(x, 0, 1, size.height, pal.frameDark.opacity(0.10)); x += 24 }
                var y: CGFloat = 0
                while y < size.height { px(0, y, size.width, 1, pal.frameDark.opacity(0.10)); y += 24 }
                let cols = [pal.frameDark, pal.titleShadow, pal.accent]
                for i in 0..<26 { px(snap(next() * size.width), snap(next() * size.height), 4, 4, cols[i % 3].opacity(0.55)) }
            case .checker:
                var row = 0, y: CGFloat = 0
                while y < size.height {
                    var col = 0, x: CGFloat = 0
                    while x < size.width {
                        if (row + col) % 2 == 0 { px(x, y, 32, 32, pal.bgDark) }
                        x += 32; col += 1
                    }
                    y += 32; row += 1
                }
                for i in 0..<14 { px(snap(next() * size.width), snap(next() * size.height), 8, 8, (i % 2 == 0 ? Color.white : pal.frameDark).opacity(0.7)) }
            case .clouds:
                for _ in 0..<7 {
                    let x = snap(next() * size.width), y = snap(next() * size.height)
                    px(x + 12, y, 24, 12, .white.opacity(0.9)); px(x + 4, y + 12, 40, 12, .white.opacity(0.9)); px(x, y + 24, 48, 12, .white.opacity(0.9))
                }
            case .sun:
                let cx = size.width * 0.78, cy = size.height * 0.16, cell: CGFloat = 8, r = 8
                for yy in -r...r {
                    for xx in -r...r where xx * xx + yy * yy <= r * r {
                        if yy > 1 && yy % 2 == 0 { continue }
                        let t = Double(yy + r) / Double(2 * r)
                        let c = t < 0.5 ? Color(red: 1, green: 0.88, blue: 0.4) : (t < 0.75 ? Color(red: 1, green: 0.62, blue: 0.26) : Color(red: 1, green: 0.31, blue: 0.6))
                        px(cx + CGFloat(xx) * cell, cy + CGFloat(yy) * cell, cell, cell, c.opacity(0.8))
                    }
                }
                for i in 0..<5 { px(0, size.height * 0.80 + CGFloat(i * i) * 3 + CGFloat(i) * 8, size.width, 2 + CGFloat(i), pal.frameDark.opacity(0.4)) }
            case .bubbles:
                for _ in 0..<18 {
                    let x = snap(next() * size.width), y = snap(next() * size.height), s = 8 + snap(next() * 12)
                    ctx.stroke(Path(CGRect(x: x, y: y, width: s, height: s)), with: .color(.white.opacity(0.3)), lineWidth: 2)
                }
            case .dither:
                var row = 0, y: CGFloat = 0
                while y < size.height {
                    var col = 0, x: CGFloat = 0
                    while x < size.width {
                        if (row + col) % 2 == 0 { px(x, y, 8, 8, pal.bgDark) }
                        x += 8; col += 1
                    }
                    y += 8; row += 1
                }
            }
        }

    }
}

/// The screen backdrop for the active style.
struct StyleBackground: View {
    @AppStorage(AppStyle.storageKey) private var styleRaw = AppStyle.pixel.rawValue
    @AppStorage(Theme.storageKey) private var themeRaw = Theme.neon.rawValue

    var body: some View {
        let style = AppStyle(rawValue: styleRaw) ?? .pixel
        Group {
            switch style.backdrop {
            case .pixel: PixelDecor().id(themeRaw)
            case .solid: Look.bg
            case .ruled: RuledPaper()
            case .sparkles: Sparkles()
            }
        }
        .ignoresSafeArea()
    }
}

/// Ledger paper: faint blue rules with a red margin line.
private struct RuledPaper: View {
    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Look.bg))
            var y: CGFloat = 28
            while y < size.height {
                ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(Look.extra2.opacity(0.7)))
                y += 28
            }
            ctx.fill(Path(CGRect(x: 30, y: 0, width: 1, height: size.height)), with: .color(Look.extra1.opacity(0.35)))
        }
    }
}

/// Y2K: a few scattered four-point stars.
private struct Sparkles: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Look.bg
                ForEach(0..<14, id: \.self) { i in
                    let x = CGFloat((i * 137) % 100) / 100, y = CGFloat((i * 71 + 13) % 100) / 100
                    Image(systemName: "sparkle")
                        .font(.system(size: CGFloat(10 + (i % 3) * 6)))
                        .foregroundStyle([Look.accent, Look.edge, Look.extra1][i % 3].opacity(0.55))
                        .position(x: x * geo.size.width, y: y * geo.size.height)
                }
            }
        }
    }
}
