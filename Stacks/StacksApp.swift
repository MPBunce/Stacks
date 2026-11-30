import SwiftData
import SwiftUI

@main
struct StacksApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(StacksStore.container)   // shared with Siri and Shortcuts
    }
}
