import Foundation

/// Words that change with the style: level names, what the vault is called, the save button and status words.
extension AppStyle {
    private var levelNames: [String] {
        switch self {
        case .pixel:
            ["Noob", "Rookie", "Squire", "Adventurer", "Coin knight", "Treasure hunter", "Gold guard", "Bread winner",
             "Hoarder", "Vault boss", "Dragon hoard", "Gold lord", "Legend", "Mythic", "Final boss"]
        case .bakery:
            ["Crumb", "Flour dust", "Dough ball", "Flatbread", "Bagel", "Pretzel", "Baguette", "Focaccia",
             "Sourdough", "Brioche", "Challah", "Croissant", "Head baker", "Golden loaf", "Bread legend"]
        case .garden:
            ["Seed", "Sprout", "Seedling", "Sapling", "Fern", "Bush", "Bloom", "Shrub",
             "Orchard", "Grove", "Oak", "Old oak", "Greenhouse", "Botanist", "Evergreen"]
        case .highRoller:
            ["Penny slots", "Nickel slots", "Table min", "Regular", "Card sharp", "High roller", "VIP", "Whale",
             "Pit boss", "Floor boss", "Casino host", "Penthouse", "House money", "Owns the house", "Legend of the strip"]
        case .terminal:
            ["guest", "user", "staff", "wheel", "sudoer", "dev", "sysop", "admin",
             "daemon", "kernel", "root", "superuser", "architect", "mainframe", "the cloud"]
        case .ledger:
            ["Clerk", "Junior clerk", "Bookkeeper", "Teller", "Head teller", "Accountant", "Auditor", "Comptroller",
             "Treasurer", "Banker", "Bank manager", "Director", "Chairman", "Old money", "Dynasty"]
        default:
            ["Pocket change", "Loose change", "Coin collector", "Side hustle", "Bread winner", "Stacking", "Paper chaser",
             "Big bread", "Stacked", "Money bags", "Bread baron", "Vault keeper", "Bag secured", "Old money", "Bread legend"]
        }
    }

    func levelTitle(_ level: Int) -> String {
        let names = levelNames
        return names[min(max(level, 1), names.count) - 1]
    }

    /// The Save tab's heading.
    var vaultName: String {
        switch self {
        case .bakery: "Bread box"
        case .ledger: "Ledger"
        case .receipt: "Savings"
        case .terminal: "~/vault"
        case .garden: "Garden"
        case .highRoller: "The bank"
        case .y2k: "my stash"
        default: "Vault"
        }
    }

    /// The button that logs a save.
    var saveVerb: String {
        switch self {
        case .pixel: "Stash coins"
        case .bakery: "Bake it"
        case .ledger: "Record deposit"
        case .receipt: "Ring it up"
        case .terminal: "git commit"
        case .brutalist: "Save it"
        case .garden: "Plant it"
        case .highRoller: "Bank it"
        case .y2k: "stash it ✦"
        default: "Stash it"
        }
    }

    /// Status words for on plan, getting close, and over.
    var statusWords: (good: String, close: String, over: String) {
        switch self {
        case .pixel: ("Safe", "Wobbly", "Crumbled")
        case .bakery: ("Rising", "Dough's thin", "Burnt")
        case .ledger: ("In good standing", "Running low", "Overdrawn")
        case .receipt: ("Approved", "Low balance", "Declined")
        case .terminal: ("ok", "warn", "err")
        case .brutalist: ("Fine", "Careful", "Broke")
        case .garden: ("Blooming", "Wilting", "Overgrown")
        case .highRoller: ("Up", "Even", "Bust")
        case .y2k: ("vibing", "eek", "oops")
        default: ("On track", "Getting close", "Over plan")
        }
    }

    /// A short line under the vault total.
    var vaultLine: String {
        switch self {
        case .bakery: "Your loaf keeps rising"
        case .garden: "Every save waters your garden"
        case .highRoller: "Chips in the bank"
        case .terminal: "bytes saved"
        case .ledger: "Balance carried forward"
        case .receipt: "Lifetime total"
        case .y2k: "saved all time ✦"
        default: "Saved all time"
        }
    }
}
