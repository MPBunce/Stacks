import SwiftUI
import UIKit

/// Color and type tokens. Everything reads the active style, so changing it and rebuilding the view tree re-skins the app.
enum Look {
    static var style: AppStyle { .current }
    private static var p: Palette { style.palette }

    // Surfaces
    static var bg: Color { p.bg }
    static var bgDark: Color { p.bgDark }
    static var bgLight: Color { p.bgLight }
    /// Tab bar and header fill.
    static var frame: Color { p.frame }
    /// Borders, rules and dividers.
    static var edge: Color { p.frameDark }
    static var frameLight: Color { p.frameLight }
    static var panel: Color { p.panel }
    static var panelDim: Color { p.panelDark }
    static var field: Color { p.field }

    // Text
    static var ink: Color { p.ink }
    static var dim: Color { p.dim }
    static var heading: Color { p.heading }

    // Accents and status
    static var accent: Color { p.accent }
    static var accentDark: Color { p.accentDark }
    static var onAccent: Color { p.onAccent }
    static var warn: Color { p.amber }
    static var good: Color { p.good }
    static var bad: Color { p.bad }
    static var track: Color { p.track }
    static var titleShadow: Color { p.titleShadow }
    static var groundTop: Color { p.groundTop }
    /// Two spare decorative colors (tiles, stickers, chips).
    static var extra1: Color { p.titleShadow }
    static var extra2: Color { p.groundTop }
    static var coin: [Character: Color] { p.coin }

    /// Pixel sections sit straight on the background on dark themes; mid-tone pixel backdrops get a soft fill
    /// so every text and status color keeps readable contrast.
    static var flatFill: Color {
        guard style == .pixel else { return p.panel }
        switch Theme.current {
        case .neon, .synth, .ice: return .clear
        case .candy, .sky, .farm, .reef: return p.panel.opacity(0.94)
        }
    }

    /// Text/icon color that reads on the frame color (tab bar).
    static var onFrame: Color {
        guard style == .pixel else { return p.ink }
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(p.frame).getRed(&r, green: &g, blue: &b, alpha: &a)
        return (0.299 * r + 0.587 * g + 0.114 * b) < 0.5 ? .white : p.ink
    }

    /// `.heavy` and `.black` mean "strong" (headings, numbers); anything lighter means body text.
    static func font(_ size: CGFloat, weight: Font.Weight = .heavy) -> Font {
        let s = style
        let strong = weight == .heavy || weight == .black
        let w = s == .pixel ? weight : (strong ? s.strongWeight : s.bodyWeight)
        // Monospaced and serif faces run wide or small; nudge the others up a touch.
        let base = s.fontDesign == .monospaced ? size : size + 1
        return .system(size: base * textScale(for: size), weight: w, design: s.fontDesign)
    }

    /// Follows the iPhone's text size setting. Big display numbers grow less than body text
    /// (the same way the system's large title does), and the growth is capped so hero amounts still fit.
    static func textScale(for size: CGFloat) -> CGFloat {
        let style: UIFont.TextStyle = size >= 28 ? .largeTitle : size >= 20 ? .title2 : size >= 14 ? .body : .footnote
        let scale = UIFontMetrics(forTextStyle: style).scaledValue(for: 100) / 100
        let cap: CGFloat = size >= 28 ? 1.25 : 1.6
        return min(max(scale, 0.85), cap)
    }
}

/// The currency used everywhere money is shown. Chosen in Settings; widgets get it from the snapshot.
enum Currency {
    static let storageKey = "currency"
    static var override: String?
    static let common = ["USD", "EUR", "GBP", "CAD", "AUD", "NZD", "JPY", "CNY", "INR", "MXN", "BRL", "CHF", "SEK", "NOK", "DKK", "SGD", "HKD", "KRW", "ZAR", "AED"]

    static var code: String {
        override
            ?? UserDefaults.standard.string(forKey: storageKey)
            ?? Locale.current.currency?.identifier
            ?? "USD"
    }

    static func name(_ code: String) -> String {
        Locale.current.localizedString(forCurrencyCode: code) ?? code
    }
}

extension Double {
    var money: String { formatted(.currency(code: Currency.code)) }
    /// Money without cents when they're zero, for tight spaces.
    var shortMoney: String { money.replacingOccurrences(of: ".00", with: "") }
}

extension View {
    /// A row icon in a slot of `width` points: icon and slot grow together with the text size,
    /// so the icon never spills over the label beside it.
    func iconSlot(_ width: CGFloat) -> some View {
        font(.system(size: 17 * Look.textScale(for: 15)))   // 17 = the body size these icons had before
            .frame(width: width * Look.textScale(for: 15))
    }

    /// Full sentences read in normal case even in all-caps styles (Pixel, Receipt, Brutalist), which
    /// keep caps for titles, labels and buttons. Lowercase styles stay lowercase.
    func sentence() -> some View {
        let case_ = AppStyle.current.textCase
        return textCase(case_ == .uppercase ? nil : case_)
    }

    /// Applies the active style's text case, type, tint and color scheme. Use on the root and every sheet.
    func styled() -> some View {
        let s = AppStyle.current
        return self
            .textCase(s.textCase)
            .fontDesign(s.fontDesign)
            .tint(Look.accent)
            .preferredColorScheme(s.colorScheme)
    }
}
