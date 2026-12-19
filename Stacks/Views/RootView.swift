import SwiftData
import SwiftUI

enum AppTab: CaseIterable {
    case today, save, budgets, stats

    var title: String {
        switch self {
        case .today: "Today"
        case .save: "Save"
        case .budgets: "Budgets"
        case .stats: "Stats"
        }
    }

    var headerTitle: String {
        switch self {
        case .today: "Stacks"
        case .save: Look.style.vaultName
        case .budgets: "Budgets"
        case .stats: "Stats"
        }
    }

    var icon: String {
        switch self {
        case .today: "house.fill"
        case .save: "banknote.fill"
        case .budgets: "list.bullet.rectangle.fill"
        case .stats: "chart.bar.fill"
        }
    }
}

struct RootView: View {
    @State private var tab: AppTab = DemoData.startTab
    @State private var showAdd = false
    @State private var showSettings = DemoData.opensSettings
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(AppStyle.storageKey) private var styleRaw = AppStyle.pixel.rawValue
    @AppStorage(Theme.storageKey) private var themeRaw = Theme.neon.rawValue
    @AppStorage(Mascot.storageKey) private var mascotRaw = Mascot.coin.rawValue
    @AppStorage(Currency.storageKey) private var currencyRaw = Currency.code
    @AppStorage(ViewMonth.storageKey) private var viewMonthRaw: Double = 0
    @AppStorage(IncomeStore.key) private var income: Double = 0
    @Environment(\.dynamicTypeSize) private var dynamicType
    @Query(sort: \Budget.createdAt) private var budgets: [Budget]
    @Query private var expenses: [Expense]
    @Query private var goals: [SavingsGoal]
    @State private var rewards = RewardCenter.shared

    /// Changes whenever something the widgets show changes.
    private var widgetKey: String {
        let cal = Calendar.current
        let spent = expenses.filter { cal.isDate($0.date, equalTo: .now, toGranularity: .month) }.reduce(0) { $0 + $1.amount }
        return "\(styleRaw)|\(themeRaw)|\(mascotRaw)|\(currencyRaw)|\(income)|\(spent)|\(expenses.count)|\(budgets.map { "\($0.name):\($0.limit)" })"
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ZStack {
                StyleBackground()
                Group {
                    switch tab {
                    case .today: NavigationStack { TodayView(openSave: { tab = .save }) }
                    case .save: NavigationStack { VaultView() }
                    case .budgets: NavigationStack { BudgetsView() }
                    case .stats: NavigationStack { StatsView() }
                    }
                }
                .frame(maxWidth: 680)   // keeps iPad layouts phone-width instead of stretched
            }
            // In the layout, not an overlay: an overlay above the NavigationStack draws on top
            // but lets taps fall through to the screen underneath.
            VStack(spacing: 0) {
                RewardBanner()
                UndoBanner()
            }
            // No padding here: when both banners are hidden this collapses to zero height,
            // so no strip shows above the tab bar.
            .background(StyleBackground())
            tabBar
        }
        .environment(\.viewMonth, ViewMonth.resolve(viewMonthRaw))
        // Rebuild everything when the look or the text size changes (Look.font reads both).
        .id(styleRaw + themeRaw + mascotRaw + currencyRaw + "\(dynamicType)")
        .styled()
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .task {
            DemoData.seedIfRequested(in: context)
            RecurringEngine.process(in: context)
            SyncCleanup.run(in: context)
        }
        .task(id: widgetKey) {
            // Runs again whenever entries or budgets change, including when iCloud brings in another device's.
            SyncCleanup.run(in: context)
            let game = GameState.make(budgets: budgets, goals: goals, income: income)
            SnapshotWriter.write(budgets: budgets, expenses: expenses, income: income, game: game)
            BudgetAlerts.check(budgets)
        }
        .onOpenURL { url in
            // The widget's "+" button.
            if url.host == "add" { showAdd = true }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { RecurringEngine.process(in: context); SyncCleanup.run(in: context) }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView().presentationBackground { StyleBackground() }.styled()
        }
        .sheet(isPresented: $showAdd) {
            AddEntryView(startSaving: tab == .save).presentationBackground { StyleBackground() }.styled()
        }
        .sheet(item: $rewards.levelUp) { reward in
            LevelUpView(reward: reward)
                .presentationDetents([.medium, .large])
                .presentationBackground { StyleBackground() }
                .styled()
        }
    }

    /// Fixed header: settings, screen title and add button. Content scrolls underneath it, never over it.
    private var header: some View {
        HStack {
            iconButton("gearshape.fill", label: "Settings", filled: false) { showSettings = true }
            Spacer()
            TitleText(text: tab.headerTitle, size: 24)
            Spacer()
            // Nothing to log against until setup makes the budgets; keep the space so the title stays centered.
            iconButton("plus", label: tab == .save ? "Add a save" : "Add an expense", filled: true) { showAdd = true }
                .opacity(budgets.isEmpty ? 0 : 1)
                .disabled(budgets.isEmpty)
                .accessibilityHidden(budgets.isEmpty)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .background(Look.bg.ignoresSafeArea(edges: .top))
        .overlay(alignment: .bottom) { headerRule }
        .zIndex(1)
    }

    @ViewBuilder private var headerRule: some View {
        switch Look.style {
        case .pixel:
            HStack(spacing: 2) {
                Rectangle().fill(Look.edge).frame(width: 16, height: 4)
                Rectangle().fill(Look.edge.opacity(0.45)).frame(height: 2)
                Rectangle().fill(Look.edge).frame(width: 4, height: 4)
            }
        case .brutalist:
            Rectangle().fill(Look.edge).frame(height: 3)
        case .ledger:
            VStack(spacing: 2) {
                Rectangle().fill(Look.extra1).frame(height: 1)
                Rectangle().fill(Look.extra1).frame(height: 1)
            }
        case .receipt:
            Rectangle().stroke(style: StrokeStyle(lineWidth: 1, dash: [4, 3])).foregroundStyle(Look.dim).frame(height: 1)
        default:
            Rectangle().fill(Look.edge.opacity(0.5)).frame(height: 0.5)
        }
    }

    private func iconButton(_ symbol: String, label: String, filled: Bool, action: @escaping () -> Void) -> some View {
        let s = Look.style
        return Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: s == .pixel || s == .brutalist ? .black : .semibold))
                .foregroundStyle(filled ? Look.onAccent : Look.heading)
                .frame(width: 36, height: 36)
                .background(filled ? Look.accent : .clear, in: RoundedRectangle(cornerRadius: s.radius > 0 ? 18 : 0))
                .overlay {
                    if filled, s == .brutalist { Rectangle().strokeBorder(Color.black, lineWidth: 3) }
                    if filled, s == .y2k { Circle().strokeBorder(Look.edge, lineWidth: 2) }
                }
        }
        .accessibilityLabel(label)
    }

    private var tabBar: some View {
        HStack(spacing: 4) {
            ForEach(AppTab.allCases, id: \.self) { tabButton($0) }
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 2)
        .background(Look.frame.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) {
            if Look.style != .pixel {
                Rectangle().fill(Look.edge.opacity(Look.style == .brutalist ? 1 : 0.5))
                    .frame(height: Look.style == .brutalist ? 3 : 0.5)
            }
        }
    }

    private func tabButton(_ t: AppTab) -> some View {
        let selected = tab == t
        let base = Look.style == .pixel ? Look.onFrame : Look.ink
        return Button { tab = t } label: {
            VStack(spacing: 3) {
                Image(systemName: t.icon).font(.system(size: 17, weight: .bold))
                Text(t.title).font(Look.font(10))
            }
            .foregroundStyle(selected ? (Look.style == .pixel ? base : Look.accentOnBg) : base.opacity(0.55))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .overlay(alignment: .top) {
                Rectangle().fill(selected ? Look.accent : Color.clear)
                    .frame(width: 28, height: Look.style == .pixel ? 4 : 2)
                    .offset(y: -8)
            }
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

extension Look {
    /// The accent when it reads as text on the background; otherwise ink.
    static var accentOnBg: Color {
        switch style {
        case .brutalist, .y2k, .receipt: ink
        default: accent
        }
    }
}
