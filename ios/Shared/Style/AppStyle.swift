import SwiftUI

/// How the whole app looks. Every screen reads its colors, type, shapes and savings art from the active style,
/// so switching it in Settings re-skins everything (widgets included, via the snapshot).
enum AppStyle: String, CaseIterable, Identifiable {
    case pixel, clean, playful, bakery, ledger, receipt, terminal, brutalist, garden, highRoller, y2k
    var id: String { rawValue }
    static let storageKey = "style"

    /// Widgets set this from the shared snapshot; the app reads the user's choice from defaults.
    static var override: AppStyle?

    static var current: AppStyle {
        override ?? AppStyle(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .pixel
    }

    var title: String {
        switch self {
        case .pixel: "Pixel"
        case .clean: "Clean"
        case .playful: "Playful"
        case .bakery: "Bakery"
        case .ledger: "Ledger"
        case .receipt: "Receipt"
        case .terminal: "Terminal"
        case .brutalist: "Brutalist"
        case .garden: "Garden"
        case .highRoller: "High roller"
        case .y2k: "Y2K"
        }
    }

    var blurb: String {
        switch self {
        case .pixel: "Retro arcade with a mascot and coin tower"
        case .clean: "Calm and simple, follows light and dark mode"
        case .playful: "Chunky, colorful cards"
        case .bakery: "Your savings rise like dough"
        case .ledger: "An old bank book with ink stamps"
        case .receipt: "Every month prints like a receipt"
        case .terminal: "Green on black, for nerds"
        case .brutalist: "Huge type, thick borders, loud"
        case .garden: "Goals grow into plants"
        case .highRoller: "Casino felt and chip stacks"
        case .y2k: "Bubbly pastels and stickers"
        }
    }

    // MARK: Shape and type

    enum CardKind { case hud, filled, outlined, ruled, paper, terminal }
    enum BarKind { case segmented, rounded, ascii, boxed }
    enum Backdrop { case pixel, solid, ruled, sparkles }
    enum Vault { case coins, columns, loaf, ledger, receipt, ascii, plants, chips, stickers }

    var card: CardKind {
        switch self {
        case .pixel: .hud
        case .brutalist, .y2k: .outlined
        case .ledger: .ruled
        case .receipt: .paper
        case .terminal: .terminal
        default: .filled
        }
    }

    var bar: BarKind {
        switch self {
        case .pixel, .receipt: .segmented
        case .terminal: .ascii
        case .brutalist: .boxed
        default: .rounded
        }
    }

    var backdrop: Backdrop {
        switch self {
        case .pixel: .pixel
        case .ledger: .ruled
        case .y2k: .sparkles
        default: .solid
        }
    }

    var vault: Vault {
        switch self {
        case .pixel: .coins
        case .clean, .playful, .brutalist: .columns
        case .bakery: .loaf
        case .ledger: .ledger
        case .receipt: .receipt
        case .terminal: .ascii
        case .garden: .plants
        case .highRoller: .chips
        case .y2k: .stickers
        }
    }

    var radius: CGFloat {
        switch self {
        case .pixel, .ledger, .receipt, .brutalist: 0
        case .terminal: 4
        case .clean, .highRoller: 14
        case .bakery: 16
        case .garden: 18
        case .playful: 20
        case .y2k: 22
        }
    }

    var fontDesign: Font.Design {
        switch self {
        case .pixel, .receipt, .terminal: .monospaced
        case .playful, .garden, .y2k: .rounded
        case .bakery, .ledger, .highRoller: .serif
        case .clean, .brutalist: .default
        }
    }

    /// Weight used where the pixel look uses its chunky heavy type (headings, numbers, labels).
    var strongWeight: Font.Weight {
        switch self {
        case .pixel, .brutalist: .heavy
        case .playful, .y2k, .highRoller: .bold
        case .receipt, .terminal: .medium
        default: .semibold
        }
    }

    var bodyWeight: Font.Weight {
        switch self {
        case .pixel, .brutalist: .semibold
        case .playful, .y2k: .medium
        default: .regular
        }
    }

    /// Labels are written in sentence case; some styles shout or whisper them.
    var textCase: Text.Case? {
        switch self {
        case .pixel, .receipt, .brutalist: .uppercase
        case .terminal, .y2k: .lowercase
        default: nil
        }
    }

    /// Only Pixel keeps the mascot, its coin tower and the color themes.
    var hasMascot: Bool { self == .pixel }

    /// nil follows the system setting.
    var colorScheme: ColorScheme? {
        switch self {
        case .clean: nil
        case .pixel: Theme.current.isLight ? .light : .dark
        case .playful, .terminal, .highRoller: .dark
        default: .light
        }
    }
}
