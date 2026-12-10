import SwiftUI

/// A grid of style previews. Each tile is drawn in its own style's colors and type, not the current one.
struct StylePicker: View {
    @Binding var selection: String

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            ForEach(AppStyle.allCases) { style in
                Button { withAnimation { selection = style.rawValue } } label: {
                    StyleTile(style: style, selected: selection == style.rawValue)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(style.title) style. \(style.blurb)")
                .accessibilityAddTraits(selection == style.rawValue ? .isSelected : [])
            }
        }
    }
}

private struct StyleTile: View {
    let style: AppStyle
    let selected: Bool

    var body: some View {
        let p = style.palette
        let r = min(style.radius, 12)
        VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: r).fill(p.bg)
                VStack(alignment: .leading, spacing: 5) {
                    Text(sample).font(.system(size: 10, weight: .medium, design: style.fontDesign))
                        .foregroundStyle(p.dim)
                        .textCase(style.textCase)
                    Text("$1,734").font(.system(size: 20, weight: style.strongWeight == .regular ? .semibold : style.strongWeight, design: style.fontDesign))
                        .foregroundStyle(p.heading)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    bar(p)
                }
                .padding(10)
            }
            .frame(height: 86)
            .overlay(RoundedRectangle(cornerRadius: r).strokeBorder(selected ? Look.accentOnBg : Look.edge.opacity(0.4), lineWidth: selected ? 3 : 1))
            HStack {
                Text(style.title).font(Look.font(13)).foregroundStyle(Look.ink)
                Spacer()
                if selected { Image(systemName: "checkmark.circle.fill").foregroundStyle(Look.good) }
            }
            Text(style.blurb).font(Look.font(10, weight: .medium)).foregroundStyle(Look.dim)
                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var sample: String {
        switch style {
        case .terminal: "$ left_to_spend"
        case .receipt: "Total left"
        default: "Left to spend"
        }
    }

    @ViewBuilder private func bar(_ p: Palette) -> some View {
        switch style.bar {
        case .segmented:
            HStack(spacing: 2) {
                ForEach(0..<10, id: \.self) { i in Rectangle().fill(i < 6 ? p.good : p.dim.opacity(0.25)) }
            }
            .frame(height: 6)
        case .ascii:
            Text("[######....]").font(.system(size: 10, design: .monospaced)).foregroundStyle(p.ink)
        case .boxed:
            Rectangle().fill(Color.black).frame(width: 60, height: 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(Rectangle().strokeBorder(Color.black, lineWidth: 2))
        case .rounded:
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(p.track)
                    Capsule().fill(p.accent).frame(width: g.size.width * 0.6)
                }
            }
            .frame(height: 6)
        }
    }
}
