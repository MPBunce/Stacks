import Foundation

/// Which debt to throw extra money at first.
enum PayoffOrder: String, CaseIterable, Identifiable {
    /// Smallest balance first: quick wins keep you going.
    case snowball
    /// Highest interest first: costs the least overall.
    case avalanche

    static let storageKey = "payoffOrder"
    var id: String { rawValue }
    var title: String { self == .snowball ? "Smallest first" : "Highest interest first" }
    var blurb: String {
        self == .snowball ? "Clear small debts fast for quick wins." : "Pay the least interest overall."
    }

    /// Unfinished debts in the order to pay them off.
    func sorted(_ debts: [SavingsGoal]) -> [SavingsGoal] {
        debts.filter { $0.isDebt && !$0.isDone }.sorted { a, b in
            switch self {
            case .snowball: a.remaining == b.remaining ? a.apr > b.apr : a.remaining < b.remaining
            case .avalanche: a.apr == b.apr ? a.remaining < b.remaining : a.apr > b.apr
            }
        }
    }
}

extension SavingsGoal {
    /// Wording that fits a pot you fill or a debt you pay down.
    var progressNoun: String { isDebt ? "paid off" : "saved" }
    var addVerb: String { isDebt ? "Make a payment" : "Add to goal" }
    var doneText: String { isDebt ? "Paid off!" : "Goal reached" }
    var historyTitle: String { isDebt ? "Payments" : "Saves" }

    /// Rough interest added each month on what's still owed.
    var monthlyInterest: Double { isDebt && apr > 0 ? remaining * apr / 100 / 12 : 0 }

    static let debtSymbols = ["creditcard", "car", "house", "graduationcap", "cross.case", "iphone", "building.columns", "person.2"]
}
