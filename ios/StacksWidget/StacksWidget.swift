import SwiftUI
import WidgetKit

// MARK: - Timeline

struct StacksEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
    let isPlaceholder: Bool
}

struct StacksProvider: TimelineProvider {
    func placeholder(in context: Context) -> StacksEntry {
        StacksEntry(date: .now, snapshot: .sample, isPlaceholder: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (StacksEntry) -> Void) {
        completion(StacksEntry(date: .now, snapshot: WidgetSnapshot.load() ?? .sample, isPlaceholder: false))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<StacksEntry>) -> Void) {
        let entry = StacksEntry(date: .now, snapshot: WidgetSnapshot.load() ?? .sample, isPlaceholder: false)
        // "Per day" changes at midnight; the app also reloads us whenever spending changes.
        let next = Calendar.current.date(byAdding: .hour, value: 1, to: .now) ?? .now.addingTimeInterval(3600)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

// MARK: - Shared bits

extension WidgetSnapshot {
    var statusColor: Color {
        switch mood {
        case .crumbled: Look.bad
        case .worried: Look.warn
        case .happy: Look.good
        }
    }

    func barColor(_ item: Item) -> Color {
        if item.saves { return Look.good }
        let f = item.fraction
        return f > 1 ? Look.bad : (f > 0.8 ? Look.accent : Look.good)
    }
}

/// Applies the user's chosen theme and mascot before anything reads `Pixel` tokens.
private func applyLook(_ s: WidgetSnapshot) {
    AppStyle.override = AppStyle(rawValue: s.style ?? "") ?? .pixel
    Theme.override = Theme(rawValue: s.theme) ?? .neon
    Mascot.override = Mascot(rawValue: s.mascot) ?? .coin
    Currency.override = s.currency
}

struct StatusChip: View {
    let text: String
    let color: Color
    var size: CGFloat = 10
    var body: some View {
        Text(text)
            .font(Look.font(size))
            .foregroundStyle(Look.style == .pixel ? Look.panel : color.readableText)
            .padding(.horizontal, 7).padding(.vertical, 2)
            .background(color, in: RoundedRectangle(cornerRadius: Look.style.radius > 0 ? 99 : 0))
    }
}

// MARK: - Small

private struct SmallView: View {
    let s: WidgetSnapshot
    var body: some View {
        if Look.style.hasMascot { pixel } else { VaultSmall(s: s) }
    }

    private var pixel: some View {
        VStack(spacing: 4) {
            HStack {
                StatusChip(text: s.statusText, color: s.statusColor)
                Spacer(minLength: 0)
            }
            MiniTower(snapshot: s)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            Rectangle().fill(Look.groundTop).frame(height: 4)
            HStack(alignment: .firstTextBaseline) {
                Text(s.isOver ? "Over" : "Left").font(Look.font(10)).foregroundStyle(Look.dim)
                Spacer(minLength: 2)
                Text(abs(s.remaining).shortMoney)
                    .font(Look.font(17))
                    .foregroundStyle(s.isOver ? Look.bad : Look.good)
                    .minimumScaleFactor(0.6).lineLimit(1)
            }
        }
    }
}

// MARK: - Medium

private struct MediumView: View {
    let s: WidgetSnapshot
    var body: some View {
        HStack(spacing: 12) {
            if Look.style.hasMascot { pixelColumn } else { VaultColumn(s: s).frame(width: 100) }
            listColumn
        }
    }

    private var pixelColumn: some View {
            VStack(spacing: 4) {
                StatusChip(text: s.statusText, color: s.statusColor)
                MiniTower(snapshot: s, maxCoins: 2, mascotWidth: 46)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                Rectangle().fill(Look.groundTop).frame(height: 4)
                Text("\(s.perDay.shortMoney) a day")
                    .font(Look.font(10)).foregroundStyle(Look.dim)
                    .minimumScaleFactor(0.7).lineLimit(1)
            }
            .frame(width: 100)
    }

    private var listColumn: some View {
            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .firstTextBaseline) {
                    Text(s.isOver ? "Over by" : "Left").font(Look.font(10)).foregroundStyle(Look.dim)
                    Spacer()
                    // Opens Stacks straight to Add Expense.
                    Link(destination: URL(string: "stacks://add")!) {
                        Image(systemName: "plus")
                            .font(.system(size: 12, weight: .black))
                            .foregroundStyle(Look.onAccent)
                            .frame(width: 22, height: 22)
                            .background(Look.accent, in: RoundedRectangle(cornerRadius: Look.style.radius > 0 ? 11 : 0))
                    }
                    .accessibilityLabel("Log an expense")
                    Text(abs(s.remaining).shortMoney)
                        .font(Look.font(18))
                        .foregroundStyle(s.isOver ? Look.bad : Look.good)
                        .minimumScaleFactor(0.6).lineLimit(1)
                }
                ForEach(s.items.prefix(4)) { item in
                    VStack(spacing: 2) {
                        HStack {
                            Text(item.name).font(Look.font(9)).foregroundStyle(Look.ink).lineLimit(1)
                            Spacer()
                            Text("\(Int((item.fraction * 100).rounded()))%").font(Look.font(9)).foregroundStyle(Look.dim)
                        }
                        ProgressBar(progress: min(item.fraction, 1), color: s.barColor(item), height: 7)
                    }
                }
            }
    }
}

// MARK: - Lock screen

private struct CircularView: View {
    let s: WidgetSnapshot
    var body: some View {
        Gauge(value: min(max(s.fraction, 0), 1)) {
            Text("Spent")
        } currentValueLabel: {
            Text("\(Int((s.fraction * 100).rounded()))%").font(.system(size: 14, weight: .heavy, design: .monospaced))
        }
        .gaugeStyle(.accessoryCircularCapacity)
    }
}

private struct RectangularView: View {
    let s: WidgetSnapshot
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text("Stacks · \(s.statusText)").font(.system(size: 12, weight: .heavy, design: .monospaced))
                Spacer(minLength: 0)
            }
            Text("\(abs(s.remaining).shortMoney) \(s.isOver ? "over" : "left")")
                .font(.system(size: 16, weight: .heavy, design: .monospaced))
            Gauge(value: min(max(s.fraction, 0), 1)) { EmptyView() }
                .gaugeStyle(.accessoryLinearCapacity)
        }
    }
}

private struct InlineView: View {
    let s: WidgetSnapshot
    var body: some View {
        Text("\(s.statusText) · \(abs(s.remaining).shortMoney) \(s.isOver ? "over" : "left")")
    }
}

// MARK: - Entry view

struct StacksWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: StacksEntry

    var body: some View {
        let s = entry.snapshot
        let _ = applyLook(s)
        content(s)
            .textCase(Look.style.textCase)
            .fontDesign(Look.style.fontDesign)
    }

    @ViewBuilder private func content(_ s: WidgetSnapshot) -> some View {
        switch family {
        case .accessoryCircular:
            CircularView(s: s).containerBackground(.clear, for: .widget)
        case .accessoryRectangular:
            RectangularView(s: s).containerBackground(.clear, for: .widget)
        case .accessoryInline:
            InlineView(s: s)
        case .systemMedium:
            MediumView(s: s)
                .padding(.horizontal, 18).padding(.vertical, 16)
                .containerBackground(for: .widget) { framed }
        default:
            SmallView(s: s)
                .padding(16)
                .containerBackground(for: .widget) { framed }
        }
    }

    /// The style's own card fill. Pixel keeps its pixel-capped rule across the top.
    @ViewBuilder private var framed: some View {
        if Look.style == .pixel {
            Look.panel
                .overlay(alignment: .top) {
                    HStack(spacing: 2) {
                        Rectangle().fill(Look.edge).frame(width: 16, height: 4)
                        Rectangle().fill(Look.edge.opacity(0.45)).frame(height: 2)
                        Rectangle().fill(Look.edge).frame(width: 4, height: 4)
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 2)
                }
        } else {
            Look.style.card == .ruled || Look.style.card == .terminal ? Look.bg : Look.panel
        }
    }
}

// MARK: - Widget

struct StacksWidget: Widget {
    let kind = "StacksWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: StacksProvider()) { entry in
            StacksWidgetEntryView(entry: entry)
                .widgetURL(URL(string: "stacks://home"))
        }
        .configurationDisplayName("Stacks")
        .description("How much you have left this month, plus your save streak.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
        .contentMarginsDisabled()
    }
}

@main
struct StacksWidgetBundle: WidgetBundle {
    var body: some Widget {
        StacksWidget()
        QuickAddWidget()
    }
}

// MARK: - Quick add

/// One tap to log spending: opens Stacks straight to Add Expense. Made for the Lock Screen.
struct QuickAddWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "StacksQuickAdd", provider: StacksProvider()) { entry in
            QuickAddView(entry: entry)
                .widgetURL(URL(string: "stacks://add"))
        }
        .configurationDisplayName("Quick Add")
        .description("Opens Stacks ready to log spending.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .systemSmall])
        .contentMarginsDisabled()
    }
}

private struct QuickAddView: View {
    @Environment(\.widgetFamily) private var family
    let entry: StacksEntry

    var body: some View {
        let s = entry.snapshot
        let _ = applyLook(s)
        let left = "\(abs(s.remaining).shortMoney) \(s.isOver ? "over" : "left")"
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "plus").font(.system(size: 24, weight: .bold))
            }
            .accessibilityLabel("Log an expense")
            .containerBackground(.clear, for: .widget)
        case .accessoryRectangular:
            HStack(spacing: 8) {
                Image(systemName: "plus.circle.fill").font(.system(size: 30))
                VStack(alignment: .leading, spacing: 1) {
                    Text("Add spending").font(.headline).widgetAccentable()
                    Text(left).font(.caption)
                }
                Spacer(minLength: 0)
            }
            .containerBackground(.clear, for: .widget)
        default:
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .black))
                    .foregroundStyle(Look.onAccent)
                    .frame(width: 46, height: 46)
                    .background(Look.accent, in: RoundedRectangle(cornerRadius: Look.style.radius > 0 ? 23 : 0))
                Spacer(minLength: 0)
                Text("Add spending").font(Look.font(15)).foregroundStyle(Look.ink)
                Text(left).font(Look.font(12)).foregroundStyle(s.isOver ? Look.bad : Look.dim)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .padding(16)
            .textCase(Look.style.textCase)
            .fontDesign(Look.style.fontDesign)
            .containerBackground(for: .widget) { Look.panel }
        }
    }
}
