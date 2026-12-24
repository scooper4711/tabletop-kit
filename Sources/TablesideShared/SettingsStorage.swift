import Foundation

/// Where an app keeps its settings: `UserDefaultsStorage` in the app, `InMemorySettingsStorage` in a demo and in tests.
///
/// The typed readers are requirements, not only extension methods: a call through `any SettingsStorage` then reaches
/// `UserDefaults`' own readers. Those take a launch argument such as `-mapMode YES`, which arrives as a string.
public protocol SettingsStorage: Sendable {
    func object(forKey key: String) -> Any?
    func string(forKey key: String) -> String?
    func bool(forKey key: String) -> Bool
    func double(forKey key: String) -> Double
    func array(forKey key: String) -> [Any]?
    func data(forKey key: String) -> Data?
    func set(_ value: Any?, forKey key: String)
    func removeObject(forKey key: String)
}

/// The typed readers, converting as `UserDefaults` does: a number reads as a string, "0.5" as 0.5, and
/// only "yes", "true" and "1" as true, in capitals or not (`NSString.boolValue` takes any word with a T or Y first).
extension SettingsStorage {
    public func string(forKey key: String) -> String? {
        let value = object(forKey: key)
        return value as? String ?? (value as? NSNumber)?.stringValue
    }

    public func bool(forKey key: String) -> Bool {
        let value = object(forKey: key)
        if let text = value as? String { return ["yes", "true", "1"].contains(text.lowercased()) }
        return (value as? NSNumber)?.boolValue ?? false
    }

    public func double(forKey key: String) -> Double {
        let value = object(forKey: key)
        return (value as? NSNumber)?.doubleValue ?? (value as? NSString)?.doubleValue ?? 0
    }

    public func array(forKey key: String) -> [Any]? { object(forKey: key) as? [Any] }

    public func data(forKey key: String) -> Data? { object(forKey: key) as? Data }
}

/// Settings kept in `UserDefaults`, read by its own readers.
///
/// A wrapper rather than a conformance of `UserDefaults`: that would make `UserDefaults` `Sendable` in every app that
/// imports this module, which its SDK declares it isn't, and break an app's own extension or subclass of it.
/// `@unchecked Sendable`: Apple documents `UserDefaults` as thread-safe.
public final class UserDefaultsStorage: SettingsStorage, @unchecked Sendable {
    /// The app's own settings.
    public static let standard = UserDefaultsStorage(.standard)

    private let defaults: UserDefaults

    public init(_ defaults: UserDefaults) {
        self.defaults = defaults
    }

    public func object(forKey key: String) -> Any? { defaults.object(forKey: key) }
    public func string(forKey key: String) -> String? { defaults.string(forKey: key) }
    public func bool(forKey key: String) -> Bool { defaults.bool(forKey: key) }
    public func double(forKey key: String) -> Double { defaults.double(forKey: key) }
    public func array(forKey key: String) -> [Any]? { defaults.array(forKey: key) }
    public func data(forKey key: String) -> Data? { defaults.data(forKey: key) }
    public func set(_ value: Any?, forKey key: String) { defaults.set(value, forKey: key) }
    public func removeObject(forKey key: String) { defaults.removeObject(forKey: key) }
}

/// Settings kept in memory only: they last as long as this object and never reach the user's real ones. Every
/// `UserDefaults` suite, even an emptied one, leaves a file in `~/Library/Preferences` that nothing deletes.
/// `@unchecked Sendable`: `lock` guards `values`.
public final class InMemorySettingsStorage: SettingsStorage, @unchecked Sendable {
    private let lock = NSLock()
    private var values: [String: Any] = [:]

    public init() {}

    public func object(forKey key: String) -> Any? { lock.withLock { values[key] } }

    public func set(_ value: Any?, forKey key: String) {
        lock.withLock { values[key] = value }
    }

    public func removeObject(forKey key: String) { set(nil, forKey: key) }
}
