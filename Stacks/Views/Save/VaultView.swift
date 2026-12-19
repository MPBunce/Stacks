import SwiftData
import SwiftUI

/// The Save tab: everything you've saved, your level and streak, goals and badges.
struct VaultView: View {
    @Query(sort: \Budget.createdAt) private var budgets: [Budget]
    @Query(sort: \SavingsGoal.createdAt) private var goals: [SavingsGoal]
    @AppStorage(IncomeStore.key) private var income: Double = 0
    @State private var showAdd = false
    @State private var showNewGoal = false
    @State private var showNewDebt = false
    @AppStorage(PayoffOrder.storageKey) private var orderRaw = PayoffOrder.snowball.rawValue
    @AppStorage(CollectionView.stickerKey) private var stickerID = ""

    private var saveGoals: [SavingsGoal] { goals.filter { !$0.isDebt } }
    private var debts: [SavingsGoal] { goals.filter(\.isDebt) }
    private var sticker: Collectible? { game.unlockedCollectibles.first { $0.id == stickerID } }

    private var game: SaveGame { GameState.make(budgets: budgets, goals: goals, income: income) }

    var body: some View {
        let g = game
        ScrollView {
            VStack(spacing: 18) {
                hero(g).accessibilityElement(children: .combine)
                streakCard(g).accessibilityElement(children: .combine)
                Button(Look.style.saveVerb) { showAdd = true }
                    .buttonStyle(PrimaryButtonStyle())
                goalsSection
                debtsSection
                badgesSection(g)
                collectionSection(g)
            }
            .padding(16)
        }
        .background(StyleBackground())
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: SavingsGoal.self) { GoalDetailView(goal: $0) }
        .navigationDestination(for: String.self) { page in
            if page == "collection" { CollectionView(game: g) } else { BadgesView(game: g) }
        }
        .sheet(isPresented: $showAdd) {
            AddEntryView(startSaving: true).presentationBackground { StyleBackground() }.styled()
        }
        .sheet(isPresented: $showNewGoal) {
            GoalEditor().presentationDetents([.large]).presentationBackground { StyleBackground() }.styled()
        }
        .sheet(isPresented: $showNewDebt) {
            GoalEditor(isDebt: true).presentationDetents([.large]).presentationBackground { StyleBackground() }.styled()
        }
    }

    private func hero(_ g: SaveGame) -> some View {
        VStack(spacing: 12) {
            VaultArt(level: g.level, progress: g.levelProgress, goals: saveGoals.map { ($0.name, $0.progress) })
                .frame(maxWidth: .infinity)
                .overlay(alignment: .topTrailing) {
                    if let sticker { Text(sticker.emoji).font(.system(size: 34)).accessibilityHidden(true) }
                }
            Text(g.total.money)
                .font(Look.font(40))
                .foregroundStyle(Look.heading)
                .minimumScaleFactor(0.5).lineLimit(1)
            Text(Look.style.vaultLine).font(Look.font(13, weight: .medium)).foregroundStyle(Look.dim)
            HStack {
                StatusPill(text: "Level \(g.level) · \(Look.style.levelTitle(g.level))", color: Look.accentDark)
                Spacer()
                Text("\(g.xp) XP").font(Look.font(12)).foregroundStyle(Look.dim)
            }
            ProgressBar(progress: g.levelProgress, color: Look.accent)
            HStack {
                ShareButton(card: .progress(g, sticker: sticker))
                Spacer()
                Text("\(g.xpToNext) XP to level \(g.level + 1)")
                    .font(Look.font(11, weight: .medium)).foregroundStyle(Look.dim).sentence()
            }
        }
        .card()
    }

    private func streakCard(_ g: SaveGame) -> some View {
        HStack(spacing: 12) {
            Image(systemName: g.streak > 0 ? "flame.fill" : "flame")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(g.streak > 0 ? Look.warn : Look.dim)
            VStack(alignment: .leading, spacing: 3) {
                Text(g.streak == 0 ? "No streak yet" : "\(g.streak)-week save streak")
                    .font(Look.font(15)).foregroundStyle(Look.ink)
                Text(g.savedThisWeek ? "Saved this week. Nice."
                     : (g.streak > 0 ? "Save anything by Sunday to keep it" : "Save anything this week to start one"))
                    .font(Look.font(12, weight: .medium)).foregroundStyle(Look.dim)
            }
            Spacer()
            if g.bestStreak > g.streak {
                VStack(spacing: 0) {
                    Text("\(g.bestStreak)").font(Look.font(16)).foregroundStyle(Look.ink)
                    Text("best").font(Look.font(10, weight: .medium)).foregroundStyle(Look.dim)
                }
            }
        }
        .card(border: g.savedThisWeek ? Look.good : nil)
    }

    private var goalsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionLabel(text: "Goals")
                Spacer()
                Button { showNewGoal = true } label: {
                    Label("New goal", systemImage: "plus").font(Look.font(12)).foregroundStyle(Look.accentOnBg)
                }
            }
            if saveGoals.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Save toward something").font(Look.font(15)).foregroundStyle(Look.ink)
                    Text("A trip, a car, an emergency fund. Reaching a goal earns \(SaveGame.xpPerGoal) XP.")
                        .font(Look.font(12, weight: .medium)).foregroundStyle(Look.dim).sentence()
                }
                .card()
                .onTapGesture { showNewGoal = true }
            }
            ForEach(saveGoals) { goal in
                NavigationLink(value: goal) { GoalRow(goal: goal) }.buttonStyle(.plain)
            }
        }
    }

    private var debtsSection: some View {
        DebtsSection(debts: debts, order: Binding(
            get: { PayoffOrder(rawValue: orderRaw) ?? .snowball }, set: { orderRaw = $0.rawValue }),
            onNew: { showNewDebt = true })
    }

    private func collectionSection(_ g: SaveGame) -> some View {
        NavigationLink(value: "collection") {
            HStack(spacing: 12) {
                Text(g.unlockedCollectibles.suffix(4).map(\.emoji).joined()).font(.system(size: 26))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Sticker collection").font(Look.font(15)).foregroundStyle(Look.ink)
                    Text("\(g.unlockedCollectibles.count) of \(Collectible.all.count) collected")
                        .font(Look.font(12, weight: .medium)).foregroundStyle(Look.dim).sentence()
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(Look.dim)
            }
            .card()
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(.plain)
    }

    private func badgesSection(_ g: SaveGame) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionLabel(text: "Badges")
                Spacer()
                NavigationLink(value: "badges") {
                    Text("\(g.earnedBadges.count) of \(g.badges.count)  ›").font(Look.font(12)).foregroundStyle(Look.accentOnBg)
                }
            }
            let shown = Array((g.earnedBadges.suffix(5) + (g.nextBadge.map { [$0] } ?? [])).suffix(6))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                ForEach(shown) { BadgeTile(badge: $0) }
            }
        }
    }
}
