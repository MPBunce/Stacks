import SwiftData
import SwiftUI

struct SettingsView: View {
    @AppStorage(AppStyle.storageKey) private var styleRaw = AppStyle.pixel.rawValue
    @AppStorage(Theme.storageKey) private var themeRaw = Theme.neon.rawValue
    @AppStorage(Mascot.storageKey) private var mascotRaw = Mascot.coin.rawValue
    @AppStorage(Currency.storageKey) private var currencyRaw = Currency.code
    @Query private var expenses: [Expense]
    @Environment(\.dismiss) private var dismiss
    @AppStorage(BudgetAlerts.enabledKey) private var alertsOn = false
    @State private var alertsBlocked = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                TitleText(text: "Settings", size: 26)
                SectionLabel(text: "Style")
                StylePicker(selection: $styleRaw)
                if AppStyle(rawValue: styleRaw) == .pixel {
                    SectionLabel(text: "Pixel colors").padding(.top, 4)
                    ForEach(Theme.allCases) { themeRow($0) }
                    SectionLabel(text: "Mascot").padding(.top, 4)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                        ForEach(Mascot.allCases) { mascotCell($0) }
                    }
                }
                SectionLabel(text: "Currency").padding(.top, 4)
                currencyRow
                SectionLabel(text: "Alerts").padding(.top, 4)
                alertsRow
                SectionLabel(text: "Data").padding(.top, 4)
                if let url = CSVExport.file(for: expenses) {
                    ShareLink(item: url) {
                        HStack {
                            Image(systemName: "square.and.arrow.up").font(.system(size: 15, weight: .bold)).foregroundStyle(Look.heading)
                            Text("Export CSV").font(Look.font(13)).foregroundStyle(Look.ink)
                            Spacer()
                            Text("\(expenses.count) entries").font(Look.font(11, weight: .medium)).foregroundStyle(Look.dim)
                        }
                        .card()
                    }
                    .buttonStyle(.plain)
                }
                Button("Done") { dismiss() }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, 8)
            }
            .padding(16)
        }
        .id(styleRaw + themeRaw + mascotRaw + currencyRaw)
    }

    private var alertsRow: some View {
        Button {
            if alertsOn {
                alertsOn = false
            } else {
                Task {
                    let granted = await BudgetAlerts.requestPermission()
                    alertsOn = granted
                    alertsBlocked = !granted
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: "bell.fill").font(.system(size: 15, weight: .black)).foregroundStyle(Look.heading)
                    Text("Budget alerts").font(Look.font(12)).foregroundStyle(Look.ink)
                    Spacer()
                    Text(alertsOn ? "On" : "Off")
                        .font(Look.font(11))
                        .foregroundStyle(alertsOn ? Look.panel : Look.ink)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(alertsOn ? Look.good : Look.panelDim)
                }
                Text(alertsBlocked
                     ? "Notifications are off for Stacks. Turn them on in the iOS Settings app."
                     : "A heads-up when a budget reaches 80% and when it goes over.")
                    .font(Look.font(11, weight: .semibold))
                    .foregroundStyle(alertsBlocked ? Look.bad : Look.dim)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
        }
        .buttonStyle(.plain)
    }

    private var currencyRow: some View {
        let codes = Currency.common.contains(currencyRaw) ? Currency.common : [currencyRaw] + Currency.common
        return Menu {
            Picker("Currency", selection: $currencyRaw) {
                ForEach(codes, id: \.self) { Text("\($0) · \(Currency.name($0))").tag($0) }
            }
        } label: {
            HStack {
                Text(currencyRaw).font(Look.font(16)).foregroundStyle(Look.heading)
                Text(Currency.name(currencyRaw)).font(Look.font(11)).foregroundStyle(Look.ink).lineLimit(1)
                Spacer()
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 13, weight: .black)).foregroundStyle(Look.dim)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
        }
    }

    private func mascotCell(_ mascot: Mascot) -> some View {
        let selected = mascotRaw == mascot.rawValue
        return Button { mascotRaw = mascot.rawValue } label: {
            VStack(spacing: 6) {
                PixelSprite(rows: mascot.rows(.happy), palette: mascot.palette())
                    .frame(height: 56)
                Text(mascot.title).font(Look.font(10)).foregroundStyle(Look.ink)
                    .minimumScaleFactor(0.7).lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .card(fill: Look.panelDim, border: selected ? Look.good : nil)
            .overlay(alignment: .topTrailing) {
                if selected {
                    Image(systemName: "checkmark").font(.system(size: 12, weight: .black))
                        .foregroundStyle(Look.good).padding(10)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func themeRow(_ theme: Theme) -> some View {
        let p = theme.palette
        let selected = themeRaw == theme.rawValue
        return Button { themeRaw = theme.rawValue } label: {
            HStack(spacing: 12) {
                HStack(spacing: 0) {
                    ForEach([p.bg, p.panel, p.frameDark, p.accent, p.good], id: \.self) { c in
                        Rectangle().fill(c).frame(width: 18, height: 28)
                    }
                }
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(Look.edge, lineWidth: 2))
                Text(theme.title).font(Look.font(12)).foregroundStyle(Look.ink)
                    .minimumScaleFactor(0.7).lineLimit(1)
                Spacer()
                if selected { Image(systemName: "checkmark").font(.system(size: 14, weight: .black)).foregroundStyle(Look.good) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(border: selected ? Look.accent : nil)
        }
        .buttonStyle(.plain)
    }
}
