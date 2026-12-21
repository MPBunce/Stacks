import SwiftUI

// MARK: - Themes

enum Decor { case grass, grid, checker, clouds, sun, bubbles, dither }

struct Palette {
    var bg, bgDark, bgLight: Color
    var bgBottom: Color? = nil          // optional vertical gradient end
    var frame, frameDark, frameLight: Color
    var panel, panelDark, field: Color
    var ink, dim: Color
    var accent, accentDark, onAccent, amber: Color
    var good, bad, heading, track, titleShadow, groundTop: Color
    var coin: [Character: Color]
    var decor: Decor
}

func hex(_ v: UInt32) -> Color {
    Color(red: Double((v >> 16) & 255) / 255, green: Double((v >> 8) & 255) / 255, blue: Double(v & 255) / 255)
}

func coinPalette(_ o: UInt32, _ y: UInt32, _ w: UInt32, _ d: UInt32, _ K: UInt32, _ p: UInt32, _ g: UInt32, _ G: UInt32) -> [Character: Color] {
    ["o": hex(o), "y": hex(y), "w": hex(w), "d": hex(d), "K": hex(K), "p": hex(p), "g": hex(g), "G": hex(G)]
}

enum Theme: String, CaseIterable, Identifiable {
    case neon, candy, sky, synth, ice, reef, farm
    var id: String { rawValue }
    static let storageKey = "theme"

    /// Widgets set this from the shared snapshot; the app reads the user's choice from defaults.
    static var override: Theme?

    static var current: Theme {
        override ?? Theme(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .neon
    }

    var title: String {
        switch self {
        case .neon: "Neon Arcade"
        case .candy: "Candy Pop"
        case .sky: "Sky High"
        case .synth: "Synthwave Sunset"
        case .ice: "Handheld Ice"
        case .reef: "Coral Reef"
        case .farm: "Farm Sim"
        }
    }

    /// Light backdrops need dark status-bar text.
    var isLight: Bool { self == .candy || self == .sky || self == .ice }

    var palette: Palette {
        switch self {
        case .neon:
            Palette(bg: hex(0x0d0b24), bgDark: hex(0x08071a), bgLight: hex(0x1a1848),
                    frame: hex(0x2b2a63), frameDark: hex(0x4de1ff), frameLight: hex(0x4a49a0),
                    panel: hex(0x1d1a45), panelDark: hex(0x2b2a63), field: hex(0x08071a),
                    ink: .white, dim: hex(0x9aa3d6),
                    accent: hex(0xffd23f), accentDark: hex(0xd98a00), onAccent: hex(0x2a1700), amber: hex(0xffd23f),
                    good: hex(0x3cf28a), bad: hex(0xff4f6d), heading: hex(0xe8ecff), track: hex(0x08071a),
                    titleShadow: hex(0xff3ea5), groundTop: hex(0x4de1ff),
                    coin: coinPalette(0x7a4a00, 0xffd23f, 0xffffff, 0xd98a00, 0x3a1a00, 0xff9db8, 0x5cff8a, 0x1fae55),
                    decor: .grid)
        case .candy:
            Palette(bg: hex(0xffe1ef), bgDark: hex(0xffd0e6), bgLight: hex(0xffeef6),
                    frame: hex(0xffb3d6), frameDark: hex(0xff7ab8), frameLight: hex(0xffd0e6),
                    panel: hex(0xfff8fc), panelDark: hex(0xf6dcec), field: .white,
                    ink: hex(0x5a2a64), dim: hex(0x7a4a86),
                    accent: hex(0xffd86b), accentDark: hex(0xffb35c), onAccent: hex(0x5a2a64), amber: hex(0x9a4d00),
                    good: hex(0x0b7a5c), bad: hex(0xc41e48), heading: hex(0x5a2a64), track: hex(0x5a2a64),
                    titleShadow: hex(0x6f3bd6), groundTop: hex(0x8be3c8),
                    coin: coinPalette(0xb8527f, 0xffd86b, 0xffffff, 0xffb35c, 0x5a2a64, 0xff8fb0, 0x8be3c8, 0x2fb58f),
                    decor: .checker)
        case .sky:
            Palette(bg: hex(0x58b6ff), bgDark: hex(0x4aa6f0), bgLight: hex(0xc4e8ff), bgBottom: hex(0xc4e8ff),
                    frame: hex(0x1f5fbf), frameDark: hex(0x123a7a), frameLight: hex(0x4f8fe0),
                    panel: .white, panelDark: hex(0xd9ecff), field: .white,
                    ink: hex(0x123a7a), dim: hex(0x3a5f99),
                    accent: hex(0xffd23f), accentDark: hex(0xe0a000), onAccent: hex(0x123a7a), amber: hex(0x9a5a00),
                    good: hex(0x15703c), bad: hex(0xc41e34), heading: hex(0x0b2d66), track: hex(0x123a7a),
                    titleShadow: hex(0x1f5fbf), groundTop: .white,
                    coin: coinPalette(0x8a5a00, 0xffd23f, 0xffffff, 0xe0a000, 0x3a2500, 0xff9db8, 0x6fdc6f, 0x2e9e4a),
                    decor: .clouds)
        case .synth:
            Palette(bg: hex(0x3b0f70), bgDark: hex(0x1b0a3d), bgLight: hex(0x5a1a9a), bgBottom: hex(0x6a1660),
                    frame: hex(0x2a1255), frameDark: hex(0xff4fd8), frameLight: hex(0x5a2a9a),
                    panel: hex(0x2a1255), panelDark: hex(0x1b0a3d), field: hex(0x12062b),
                    ink: hex(0xfff0ff), dim: hex(0xc9a6ff),
                    accent: hex(0x00f0ff), accentDark: hex(0x0aa7b5), onAccent: hex(0x1b0a3d), amber: hex(0xffcc33),
                    good: hex(0x00f0b4), bad: hex(0xff5c7a), heading: hex(0xfff0ff), track: hex(0x12062b),
                    titleShadow: hex(0xff4fd8), groundTop: hex(0x00f0ff),
                    coin: coinPalette(0x5b1060, 0xffe066, 0xffffff, 0xff9f43, 0x3b0f4d, 0xff7ab8, 0x00f0ff, 0x0aa7b5),
                    decor: .sun)
        case .ice:
            Palette(bg: hex(0x7fa3c7), bgDark: hex(0x6f93b7), bgLight: hex(0x8fb3d7),
                    frame: hex(0x2f4a6b), frameDark: hex(0x0f1b2d), frameLight: hex(0x4f6f95),
                    panel: hex(0xdcecf7), panelDark: hex(0xa9c6df), field: hex(0xeef6fb),
                    ink: hex(0x0f1b2d), dim: hex(0x1f3550),
                    accent: hex(0xdcecf7), accentDark: hex(0x7fa3c7), onAccent: hex(0x0f1b2d), amber: hex(0x0f1b2d),
                    good: hex(0x0f1b2d), bad: hex(0x0f1b2d), heading: hex(0x0f1b2d), track: hex(0x7fa3c7),
                    titleShadow: hex(0x0f1b2d), groundTop: hex(0xdcecf7),
                    coin: coinPalette(0x0f1b2d, 0xdcecf7, 0xffffff, 0x7fa3c7, 0x0f1b2d, 0x7fa3c7, 0x7fa3c7, 0x2f4a6b),
                    decor: .dither)
        case .reef:
            Palette(bg: hex(0x0b3c49), bgDark: hex(0x06252d), bgLight: hex(0x0e6e7e), bgBottom: hex(0x06252d),
                    frame: hex(0x072a33), frameDark: hex(0xff6f59), frameLight: hex(0x0e6e7e),
                    panel: hex(0xe6fbff), panelDark: hex(0xc3eaf1), field: .white,
                    ink: hex(0x0b3c49), dim: hex(0x2f6a78),
                    accent: hex(0xff6f59), accentDark: hex(0xc9452f), onAccent: hex(0x3b0d05), amber: hex(0x9a5800),
                    good: hex(0x08705f), bad: hex(0xd7263d), heading: hex(0xe6fbff), track: hex(0x06252d),
                    titleShadow: hex(0x06252d), groundTop: hex(0x2ec4b6),
                    coin: coinPalette(0x7a4a00, 0xffd23f, 0xffffff, 0xe0a000, 0x3a1a00, 0xff9db8, 0x2ec4b6, 0x0e8a80),
                    decor: .bubbles)
        case .farm:
            Palette(bg: Color(red: 0.42, green: 0.68, blue: 0.30), bgDark: Color(red: 0.33, green: 0.57, blue: 0.24), bgLight: Color(red: 0.52, green: 0.77, blue: 0.36),
                    frame: Color(red: 0.62, green: 0.38, blue: 0.17), frameDark: Color(red: 0.36, green: 0.20, blue: 0.09), frameLight: Color(red: 0.80, green: 0.55, blue: 0.27),
                    panel: Color(red: 0.98, green: 0.90, blue: 0.68), panelDark: Color(red: 0.90, green: 0.78, blue: 0.52), field: Color(red: 1.0, green: 0.96, blue: 0.82),
                    ink: Color(red: 0.33, green: 0.18, blue: 0.07), dim: Color(red: 0.45, green: 0.30, blue: 0.15),
                    accent: Color(red: 1.0, green: 0.80, blue: 0.20), accentDark: Color(red: 0.80, green: 0.52, blue: 0.10),
                    onAccent: Color(red: 0.33, green: 0.18, blue: 0.07), amber: Color(red: 0.58, green: 0.31, blue: 0.02),
                    good: Color(red: 0.14, green: 0.45, blue: 0.14), bad: Color(red: 0.68, green: 0.15, blue: 0.13),
                    heading: Color(red: 0.20, green: 0.10, blue: 0.04), track: Color(red: 0.25, green: 0.13, blue: 0.05),
                    titleShadow: Color(red: 0.36, green: 0.20, blue: 0.09), groundTop: Color(red: 0.52, green: 0.77, blue: 0.36),
                    coin: coinPalette(0x733f0d, 0xffcc33, 0xffffff, 0xcc8419, 0x401a00, 0xff8c80, 0x8cd94d, 0x408c33),
                    decor: .grass)
        }
    }
}

