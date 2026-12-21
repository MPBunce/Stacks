import SwiftUI

/// A color that follows light and dark mode (Clean is the only style that does).
private func dyn(_ light: UInt32, _ dark: UInt32) -> Color {
    Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex(dark)) : UIColor(hex(light)) })
}

private let gold = coinPalette(0x7a4a00, 0xffd23f, 0xffffff, 0xd98a00, 0x3a1a00, 0xff9db8, 0x5cff8a, 0x1fae55)

/// Builds a palette from the handful of colors a flat style needs.
private func flat(bg: Color, panel: Color, panelDim: Color, edge: Color, ink: Color, dim: Color,
                  accent: Color, onAccent: Color, warn: Color, good: Color, bad: Color, track: Color,
                  heading: Color? = nil, frame: Color? = nil, field: Color? = nil,
                  extra1: Color? = nil, extra2: Color? = nil) -> Palette {
    Palette(bg: bg, bgDark: bg, bgLight: edge,
            frame: frame ?? panel, frameDark: edge, frameLight: panelDim,
            panel: panel, panelDark: panelDim, field: field ?? panel,
            ink: ink, dim: dim,
            accent: accent, accentDark: accent, onAccent: onAccent, amber: warn,
            good: good, bad: bad, heading: heading ?? ink, track: track,
            titleShadow: extra1 ?? accent, groundTop: extra2 ?? good,
            coin: gold, decor: .grid)
}

extension AppStyle {
    var palette: Palette {
        switch self {
        case .pixel:
            Theme.current.palette
        case .clean:
            flat(bg: dyn(0xF6F5F2, 0x0F0F10), panel: dyn(0xFFFFFF, 0x1C1C1E), panelDim: dyn(0xEFEDE7, 0x2C2C2E),
                 edge: dyn(0xE3E1DA, 0x2C2C2E), ink: dyn(0x1A1A1A, 0xF2F2F2), dim: dyn(0x6E6E73, 0x9A9AA0),
                 accent: dyn(0xBA7517, 0xEF9F27), onAccent: dyn(0xFFFFFF, 0x1A1203), warn: dyn(0xB26A00, 0xF0A040),
                 good: dyn(0x1D8A66, 0x4CC79A), bad: dyn(0xC93434, 0xFF6B6B), track: dyn(0xE8E6E0, 0x2C2C2E),
                 frame: dyn(0xFFFFFF, 0x161618))
        case .playful:
            flat(bg: hex(0x26215C), panel: hex(0x3C3489), panelDim: hex(0x4A41A0), edge: hex(0x534AB7),
                 ink: .white, dim: hex(0xCECBF6), accent: hex(0xEF9F27), onAccent: hex(0x412402),
                 warn: hex(0xFAC775), good: hex(0x5DCAA5), bad: hex(0xF0718A), track: hex(0x26215C),
                 frame: hex(0x1E1A4A), field: hex(0x1E1A4A), extra1: hex(0xD4537E), extra2: hex(0x1D9E75))
        case .bakery:
            flat(bg: hex(0xFBF3E4), panel: hex(0xF3E2C4), panelDim: hex(0xEAD8B8), edge: hex(0xC98B45),
                 ink: hex(0x4A2C14), dim: hex(0x8A6A4A), accent: hex(0x9C5A22), onAccent: hex(0xFFF7EA),
                 warn: hex(0xA86400), good: hex(0x4F7A2A), bad: hex(0xB03A2E), track: hex(0xEAD8B8),
                 frame: hex(0xF6E8CF), field: hex(0xFFFAF0), extra1: hex(0xC98B45), extra2: hex(0xE8C690))
        case .ledger:
            flat(bg: hex(0xF6F1E3), panel: hex(0xF6F1E3), panelDim: hex(0xE8DFC6), edge: hex(0x1F2A44),
                 ink: hex(0x1F2A44), dim: hex(0x5E6A85), accent: hex(0x1F2A44), onAccent: hex(0xF6F1E3),
                 warn: hex(0x9A5A00), good: hex(0x0F6E56), bad: hex(0xA32D2D), track: hex(0xE2D9C2),
                 frame: hex(0xEFE7D2), field: hex(0xFFFDF6), extra1: hex(0xA32D2D), extra2: hex(0xC9D3E6))
        case .receipt:
            flat(bg: hex(0xE9E8E4), panel: .white, panelDim: hex(0xEDEDED), edge: hex(0x222222),
                 ink: hex(0x222222), dim: hex(0x6B6B6B), accent: hex(0x222222), onAccent: .white,
                 warn: hex(0x8A5A00), good: hex(0x1E6B3A), bad: hex(0xB3261E), track: hex(0xDDDDDD))
        case .terminal:
            flat(bg: hex(0x0A0F0A), panel: hex(0x0A0F0A), panelDim: hex(0x12301C), edge: hex(0x1F5130),
                 ink: hex(0x5BE37D), dim: hex(0x2E8B47), accent: hex(0x5BE37D), onAccent: hex(0x0A0F0A),
                 warn: hex(0xF0C94A), good: hex(0xB8FFC8), bad: hex(0xFF5F56), track: hex(0x12301C),
                 heading: hex(0xB8FFC8), frame: hex(0x0D140D), field: hex(0x0D140D))
        case .brutalist:
            flat(bg: .white, panel: .white, panelDim: hex(0xF2F2F2), edge: .black,
                 ink: .black, dim: hex(0x3A3A3A), accent: hex(0xFFE14D), onAccent: .black,
                 warn: hex(0xC25E00), good: hex(0x008A3A), bad: hex(0xE0301E), track: .white,
                 extra1: hex(0x4DB8FF), extra2: hex(0xFF5A36))
        case .garden:
            flat(bg: hex(0xEEF4E6), panel: hex(0xF8FBF3), panelDim: hex(0xDCE9CC), edge: hex(0x9DBB84),
                 ink: hex(0x25401A), dim: hex(0x5B7A4A), accent: hex(0x3B6D11), onAccent: .white,
                 warn: hex(0x9A6A00), good: hex(0x2F7A1F), bad: hex(0xB4412F), track: hex(0xDCE9CC),
                 frame: hex(0xE2ECD5), field: .white, extra1: hex(0x97C459), extra2: hex(0x639922))
        case .highRoller:
            flat(bg: hex(0x0E4D33), panel: hex(0x0B4029), panelDim: hex(0x14583C), edge: hex(0xC9A43B),
                 ink: hex(0xF4E7C1), dim: hex(0xA9C9B4), accent: hex(0xF0D27A), onAccent: hex(0x3A2A05),
                 warn: hex(0xF0B44A), good: hex(0x9BE3B0), bad: hex(0xFF7A6B), track: hex(0x0A3B27),
                 heading: hex(0xF0D27A), frame: hex(0x0A3B27), field: hex(0x0A3B27),
                 extra1: hex(0xC9372C), extra2: hex(0x1F5FBF))
        case .y2k:
            flat(bg: hex(0xF3E8FF), panel: .white, panelDim: hex(0xEFE3FF), edge: hex(0xB794F6),
                 ink: hex(0x3B1C63), dim: hex(0x7C5BAF), accent: hex(0xFF9ED8), onAccent: hex(0x3B1C63),
                 warn: hex(0xA86200), good: hex(0x0E8A6A), bad: hex(0xD6336C), track: hex(0xEFE3FF),
                 extra1: hex(0xB5F5E0), extra2: hex(0xFFE38A))
        }
    }
}
