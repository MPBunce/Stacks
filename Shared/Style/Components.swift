import SwiftUI

// MARK: - Card

/// A section box drawn the active style's way. `border` tints its edge to flag status or category.
struct Card: ViewModifier {
    var fill: Color?
    var border: Color?

    func body(content: Content) -> some View {
        let s = Look.style
        let shape = RoundedRectangle(cornerRadius: s.radius, style: .continuous)
        switch s.card {
        case .hud:
            let c = border ?? Look.edge
            content
                .padding(.top, 16).padding(.bottom, 8)
                .padding(.horizontal, (fill ?? Look.flatFill) == .clear ? 2 : 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(fill ?? Look.flatFill)
                .contentShape(Rectangle())
                .overlay(alignment: .top) {
                    HStack(spacing: 2) {
                        Rectangle().fill(c).frame(width: 12, height: 4)
                        Rectangle().fill(c.opacity(0.45)).frame(height: 2)
                        Rectangle().fill(c).frame(width: 4, height: 4)
                    }
                }
        case .filled:
            content
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(fill ?? Look.panel, in: shape)
                .overlay(shape.strokeBorder(border ?? .clear, lineWidth: 1.5))
                .contentShape(shape)
        case .outlined:
            let w: CGFloat = s == .brutalist ? 3 : 2
            content
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(fill ?? Look.panel, in: shape)
                .overlay(shape.strokeBorder(border ?? Look.edge, lineWidth: w))
                .background(s == .brutalist ? Color.black.offset(x: 5, y: 5) : nil)
                .contentShape(shape)
        case .ruled:
            content
                .padding(.vertical, 12).padding(.horizontal, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(fill ?? .clear)
                .overlay(alignment: .top) {
                    VStack(spacing: 2) {
                        Rectangle().fill(border ?? Look.edge).frame(height: 1)
                        Rectangle().fill(border ?? Look.edge).frame(height: 1)
                    }
                }
                .contentShape(Rectangle())
        case .paper:
            content
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(fill ?? Look.panel)
                .overlay(alignment: .top) {
                    Rectangle().stroke(style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                        .foregroundStyle(border ?? Look.dim).frame(height: 1.5)
                }
                .contentShape(Rectangle())
        case .terminal:
            content
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(fill ?? .clear, in: shape)
                .overlay(shape.strokeBorder(border ?? Look.edge, lineWidth: 1))
                .contentShape(shape)
        }
    }
}

extension View {
    func card(fill: Color? = nil, border: Color? = nil) -> some View {
        modifier(Card(fill: fill, border: border))
    }
}

// MARK: - Text

/// Screen and sheet titles. Pixel gets its chunky drop shadow; other styles a plain heading.
struct TitleText: View {
    let text: String
    var size: CGFloat = 30

    var body: some View {
        if Look.style == .pixel {
            ZStack {
                Text(text).foregroundStyle(Look.titleShadow).offset(x: 3, y: 3)
                Text(text).foregroundStyle(Look.titleShadow).offset(x: -2, y: 0)
                Text(text).foregroundStyle(Look.titleShadow).offset(x: 2, y: 0)
                Text(text).foregroundStyle(Look.titleShadow).offset(x: 0, y: -2)
                Text(text).foregroundStyle(Look.accent)
            }
            .font(Look.font(size))
            .tracking(2)
        } else {
            Text(Look.style == .terminal ? "> " + text : text)
                .font(Look.font(size * (Look.style == .brutalist ? 1 : 0.8)))
                .foregroundStyle(Look.heading)
        }
    }
}

/// A small heading above a group of fields or rows.
struct SectionLabel: View {
    let text: String
    var body: some View {
        Text(text).font(Look.font(13)).foregroundStyle(Look.heading)
    }
}

/// A short status word on a colored pill.
struct StatusPill: View {
    let text: String
    let color: Color
    var body: some View {
        Text(text)
            .font(Look.font(11))
            .foregroundStyle(Look.style == .pixel ? Look.panel : color.readableText)
            .padding(.horizontal, 10).padding(.vertical, 4)
            .background(color, in: RoundedRectangle(cornerRadius: Look.style.radius > 0 ? 99 : 0))
    }
}

// MARK: - Button

struct PrimaryButtonStyle: ButtonStyle {
    var fill: Color = Look.accent
    var textColor: Color = Look.onAccent
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let s = Look.style
        let pressed = configuration.isPressed && isEnabled
        let shape = RoundedRectangle(cornerRadius: s.radius, style: .continuous)
        configuration.label
            .font(Look.font(16))
            .foregroundStyle(isEnabled ? textColor : Look.dim)
            .padding(.horizontal, 18).padding(.vertical, 13)
            .frame(maxWidth: .infinity)
            .background(isEnabled ? fill : Look.panelDim, in: shape)
            .overlay {
                switch s {
                case .pixel: VStack { Spacer(); Rectangle().fill(Color.black.opacity(0.3)).frame(height: 4) }
                case .brutalist: shape.strokeBorder(Color.black, lineWidth: 3)
                case .y2k: shape.strokeBorder(Look.edge, lineWidth: 2)
                case .terminal: shape.strokeBorder(Look.ink, lineWidth: 1)
                default: EmptyView()
                }
            }
            .background(s == .brutalist ? Color.black.offset(x: pressed ? 2 : 4, y: pressed ? 2 : 4) : nil)
            .offset(y: pressed ? 2 : 0)
            .scaleEffect(pressed && s != .pixel && s != .brutalist ? 0.98 : 1)
    }
}

/// A selectable chip for budgets, goals and options.
struct Chip: View {
    let label: String
    var icon: String? = nil
    let on: Bool
    var color: Color = Look.good
    let action: () -> Void

    var body: some View {
        let s = Look.style
        let shape = RoundedRectangle(cornerRadius: s.radius > 0 ? 99 : 0, style: .continuous)
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon { Image(systemName: icon) }
                Text(label).font(Look.font(12))
            }
            .foregroundStyle(on ? color.readableText : Look.ink)
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(on ? color : Look.panelDim, in: shape)
            .overlay(shape.strokeBorder(s == .pixel || s == .brutalist ? Look.edge : .clear, lineWidth: s == .pixel ? 3 : 2))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Progress bar

/// `progress` is the fraction used; above 1 means over. `neutral` stays green until it overflows.
struct ProgressBar: View {
    var progress: Double
    var neutral = false
    var color: Color? = nil
    var height: CGFloat = 10

    var body: some View {
        content
            .accessibilityElement()
            .accessibilityLabel("Progress")
            .accessibilityValue("\(Int((min(max(progress, 0), 1) * 100).rounded())) percent")
    }

    @ViewBuilder private var content: some View {
        let p = min(max(progress, 0), 1)
        let tint = color ?? (progress > 1 ? Look.bad : ((p > 0.8 && !neutral) ? Look.warn : Look.good))
        switch Look.style.bar {
        case .segmented:
            let segments = Look.style == .receipt ? 24 : 16
            let filled = p > 0 ? ceil(p * Double(segments)) : 0
            HStack(spacing: Look.style == .receipt ? 2 : 3) {
                ForEach(0..<segments, id: \.self) { i in
                    Rectangle().fill(Double(i) < filled ? tint : Look.dim.opacity(0.22))
                }
            }
            .frame(height: height)
        case .ascii:
            let cells = 20, filled = Int((p * Double(cells)).rounded())
            Text("[" + String(repeating: "#", count: filled) + String(repeating: ".", count: cells - filled) + "]")
                .font(.system(size: 13, weight: .medium, design: .monospaced))
                .foregroundStyle(tint)
                .lineLimit(1).minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity, alignment: .leading)
        case .boxed:
            GeometryReader { geo in
                Rectangle().fill(Color.black).frame(width: geo.size.width * p)
            }
            .frame(height: height + 6)
            .background(Look.panel)
            .overlay(Rectangle().strokeBorder(Color.black, lineWidth: 3))
        case .rounded:
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Look.track)
                    Capsule().fill(tint).frame(width: p > 0 ? max(geo.size.width * p, height) : 0)
                }
            }
            .frame(height: height)
        }
    }
}

// MARK: - Text field

struct InputField: View {
    let placeholder: String
    @Binding var text: String
    var keyboard: UIKeyboardType = .default

    var body: some View {
        let s = Look.style
        let shape = RoundedRectangle(cornerRadius: min(s.radius, 12), style: .continuous)
        TextField("", text: $text, prompt: Text(placeholder).foregroundStyle(Look.dim.opacity(0.7)))
            .font(Look.font(18, weight: .medium))
            .foregroundStyle(Look.ink)
            .keyboardType(keyboard)
            .padding(12)
            .background(Look.field, in: shape)
            .overlay {
                if s == .pixel || s == .ledger || s == .receipt {
                    VStack { Spacer(); Rectangle().fill(Look.edge).frame(height: s == .pixel ? 3 : 1) }
                } else {
                    shape.strokeBorder(Look.edge.opacity(s == .brutalist ? 1 : 0.6), lineWidth: s == .brutalist ? 3 : 1)
                }
            }
    }
}

/// A small filled button for header actions like Edit or Add.
struct SmallButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let s = Look.style
        let shape = RoundedRectangle(cornerRadius: s.radius > 0 ? 99 : 0, style: .continuous)
        configuration.label
            .font(Look.font(12))
            .foregroundStyle(Look.onAccent)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(Look.accent, in: shape)
            .overlay(shape.strokeBorder(s == .pixel || s == .brutalist ? Look.edge : .clear, lineWidth: 2))
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

extension Color {
    /// Near-black on light colors, white on dark ones.
    var readableText: Color {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        return (0.299 * r + 0.587 * g + 0.114 * b) > 0.6 ? Color(white: 0.1) : .white
    }
}
