import SwiftUI

/// Shown instead of the app when the data store can't be opened, rather than crashing.
/// Nothing is deleted: the data stays on disk for the next launch to try again.
struct StoreErrorView: View {
    let error: Error

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "externaldrive.badge.exclamationmark")
                .font(.system(size: 44)).foregroundStyle(Look.bad)
                .accessibilityHidden(true)
            TitleText(text: "Couldn't open your data", size: 22)
            Text("Your entries are still on this iPhone. Free up some storage, then close and reopen Stacks.")
                .font(Look.font(14, weight: .medium)).foregroundStyle(Look.dim).sentence()
                .multilineTextAlignment(.center)
            Text(error.localizedDescription)
                .font(Look.font(11, weight: .medium)).foregroundStyle(Look.dim.opacity(0.7))
                .multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(StyleBackground())
        .styled()
    }
}
