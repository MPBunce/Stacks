import SwiftData
import SwiftUI

/// The Save tab: everything you've saved, your level and streak, goals and badges.
struct VaultView: View {
    @Query(sort: \Budget.createdAt) private var budgets: [Budget]
    @Query(sort: \SavingsGoal.createdAt) private var goals: [SavingsGoal]
    @AppStorage(IncomeStore.key) private var income: Double = 0
    @State private var showAdd = false
    @State private var showNewGoal = false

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
                badgesSection(g)
            }
            .padding(16)
        }
        .background(StyleBackground())
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: SavingsGoal.self) { GoalDetailView(goal: $0) }
        .navigationDestination(for: String.self) { _ in BadgesView(game: g) }
        .sheet(isPresented: $showAdd) {
            AddEntryView(startSaving: true).presentationBackground { StyleBackground() }.styled()
        }
        .sheet(isPresented: $showNewGoal) {
            GoalEditor().presentationDetents([.large]).presentationBackground { StyleBackground() }.styled()
        }
    }

    private func hero(_ g: SaveGame) -> some View {
        VStack(spacing: 12) {
            VaultArt(level: g.level, progress: g.levelProgress, goals: goals.map { ($0.name, $0.progress) })
                .frame(maxWidth: .infinity)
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
            Text("\(g.xpToNext) XP to level \(g.level + 1)")
                .font(Look.font(11, weight: .medium)).foregroundStyle(Look.dim)
                .frame(maxWidth: .infinity, alignment: .trailing)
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
            if goals.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Save toward something").font(Look.font(15)).foregroundStyle(Look.ink)
                    Text("A trip, a car, an emergency fund. Reaching a goal earns \(SaveGame.xpPerGoal) XP.")
                        .font(Look.font(12, weight: .medium)).foregroundStyle(Look.dim)
                }
                .card()
                .onTapGesture { showNewGoal = true }
            }
            ForEach(goals) { goal in
                NavigationLink(value: goal) { GoalRow(goal: goal) }.buttonStyle(.plain)
            }
        }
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

/// One badge: earned ones in color, locked ones greyed out with progress.
struct BadgeTile: View {
    let badge: Badge

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: badge.earned ? badge.symbol : "lock.fill")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(badge.earned ? Look.accentOnBg : Look.dim.opacity(0.6))
                .frame(height: 28)
            Text(badge.title)
                .font(Look.font(11))
                .foregroundStyle(badge.earned ? Look.ink : Look.dim)
                .lineLimit(1).minimumScaleFactor(0.7)
            if !badge.earned {
                ProgressBar(progress: badge.progress, color: Look.dim, height: 4)
            }
        }
        .frame(maxWidth: .infinity)
        .card(fill: badge.earned ? nil : Look.panelDim.opacity(0.5))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(badge.title), \(badge.earned ? "earned" : "locked"). \(badge.detail)")
    }
}

/// Every badge, with what it takes to earn the locked ones.
struct BadgesView: View {
    let game: SaveGame

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                BackButton()
                TitleText(text: "Badges", size: 26)
                Text("\(game.earnedBadges.count) of \(game.badges.count) earned")
                    .font(Look.font(13, weight: .medium)).foregroundStyle(Look.dim)
                ForEach(game.badges) { badge in
                    HStack(spacing: 12) {
                        Image(systemName: badge.earned ? badge.symbol : "lock.fill")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(badge.earned ? Look.accentOnBg : Look.dim)
                            .frame(width: 32)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(badge.title).font(Look.font(14)).foregroundStyle(Look.ink)
                            Text(badge.detail).font(Look.font(12, weight: .medium)).foregroundStyle(Look.dim)
                            if !badge.earned { ProgressBar(progress: badge.progress, color: Look.accent, height: 6) }
                        }
                        Spacer()
                        if badge.earned { Image(systemName: "checkmark.circle.fill").foregroundStyle(Look.good) }
                    }
                    .card()
                }
            }
            .padding(16)
        }
        .background(StyleBackground())
        .toolbar(.hidden, for: .navigationBar)
    }
}

/// "‹ Back" for pushed screens (the navigation bar is hidden app-wide).
struct BackButton: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        Button { dismiss() } label: {
            HStack(spacing: 6) {
                Image(systemName: "chevron.left").font(.system(size: 13, weight: .bold))
                Text("Back").font(Look.font(13))
            }
            .foregroundStyle(Look.accentOnBg)
        }
        .buttonStyle(.plain)
    }
}
