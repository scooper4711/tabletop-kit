import Foundation

/// Where an app keeps its settings: `UserDefaults` in the app, `InMemorySettingsStorage` in a demo and in tests.
///
/// The typed readers are requirements, not only extension methods: a call through `any SettingsStorage` then reaches
/// `UserDefaults`' own readers. Those take a launch argument such as `-mapMode YES`, which arrives as a string.
public protocol SettingsStorage: AnyObject, Sendable {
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

/// This also makes `UserDefaults` `Sendable`, which Apple documents as thread-safe but doesn't declare.
extension UserDefaults: SettingsStorage {}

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
