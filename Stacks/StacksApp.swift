import SwiftData
import SwiftUI

@main
struct StacksApp: App {
    init() {
        #if DEBUG
        // Screenshot runs: STACKS_STYLE picks the style; STACKS_DEMO starts on the current month.
        let env = ProcessInfo.processInfo.environment
        if let style = env["STACKS_STYLE"] { UserDefaults.standard.set(style, forKey: AppStyle.storageKey) }
        if env["STACKS_DEMO"] == "1" { UserDefaults.standard.set(0.0, forKey: ViewMonth.storageKey) }
        #endif
        // Income, currency and reward records follow you between devices (not in demo runs).
        if ProcessInfo.processInfo.environment["STACKS_DEMO"] == nil { CloudSettings.shared.start() }
    }

    var body: some Scene {
        WindowGroup {
            switch StacksStore.load {
            case .success(let container):
                RootView().modelContainer(container)   // shared with Siri and Shortcuts
            case .failure(let error):
                StoreErrorView(error: error)
            }
        }
    }
}
