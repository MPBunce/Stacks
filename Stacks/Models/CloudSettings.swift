import Foundation

/// Keeps the settings that shape your numbers the same on every device, through iCloud's
/// key-value store: income (and its history), currency, payoff order, the pinned sticker, and
/// which rewards have already been celebrated. Look and feel (style, colors) stays per device.
///
/// Settings stay in `UserDefaults` (so `@AppStorage` keeps working) and are mirrored both ways.
/// Celebration records merge instead of overwriting, so no device celebrates something twice
/// and none forgets what another already showed.
@MainActor
final class CloudSettings {
    static let shared = CloudSettings()

    /// Last write wins.
    static let plainKeys = [IncomeStore.key, IncomeStore.logKey, Currency.storageKey,
                            PayoffOrder.storageKey, CollectionView.stickerKey]
    /// Highest number wins.
    static let maxKeys = [RewardCenter.bestLevelKey, RewardCenter.stickersKey]
    /// Lists are combined.
    static let unionKeys = [RewardCenter.celebratedKey]
    static var allKeys: [String] { plainKeys + maxKeys + unionKeys }

    private let cloud: NSUbiquitousKeyValueStore
    private let defaults: UserDefaults
    private var started = false

    init(cloud: NSUbiquitousKeyValueStore = .default, defaults: UserDefaults = .standard) {
        self.cloud = cloud
        self.defaults = defaults
    }

    func start() {
        guard !started else { return }
        started = true
        NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: cloud, queue: .main
        ) { [weak self] note in
            let keys = note.userInfo?[NSUbiquitousKeyValueStoreChangedKeysKey] as? [String]
            MainActor.assumeIsolated { self?.pull(keys) }
        }
        NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: defaults, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.push() }
        }
        cloud.synchronize()
        // The shared copy wins on launch, so a new device picks up income and currency right away.
        pull(nil)
        push()
    }

    /// iCloud → this device.
    func pull(_ keys: [String]?) {
        for key in keys ?? Self.allKeys where Self.allKeys.contains(key) {
            guard let remote = cloud.object(forKey: key) else { continue }
            let merged = merge(key, incoming: remote, existing: defaults.object(forKey: key))
            if !same(merged, defaults.object(forKey: key)) { defaults.set(merged, forKey: key) }
        }
    }

    /// This device → iCloud. Only sends what changed, so the two directions never loop.
    func push() {
        for key in Self.allKeys {
            guard let local = defaults.object(forKey: key) else { continue }
            let merged = merge(key, incoming: local, existing: cloud.object(forKey: key))
            if !same(merged, cloud.object(forKey: key)) { cloud.set(merged, forKey: key) }
            if !same(merged, local) { defaults.set(merged, forKey: key) }
        }
    }

    /// Combines the value arriving (`incoming`) with the one already there. Plain keys take the
    /// incoming value; reward records keep the best of both.
    func merge(_ key: String, incoming: Any, existing: Any?) -> Any {
        if Self.maxKeys.contains(key) {
            return max((incoming as? Int) ?? 0, (existing as? Int) ?? 0)
        }
        if Self.unionKeys.contains(key) {
            return Set((incoming as? [String]) ?? []).union((existing as? [String]) ?? []).sorted()
        }
        return incoming
    }

    private func same(_ a: Any?, _ b: Any?) -> Bool {
        switch (a, b) {
        case (nil, nil): true
        case let (a as NSObject, b as NSObject): a.isEqual(b)
        default: false
        }
    }
}
