import Foundation
import Testing
@testable import TablesideShared

@Suite struct SettingsStorageTests {
    /// Values the user's defaults can hold. A launch argument, such as `-mapMode YES`, is always a string.
    private static let values: [String: any Sendable] = [
        "yes": "YES", "no": "NO", "true": "true", "one": "1", "zero": "0", "half": "0.5", "words": "two words",
        "y": "Y", "two": "2", "spaced": " YES", "empty": "",
        "on": true, "off": false, "whole": 3, "fraction": 1.5, "data": Data([1, 2]), "list": ["a", "b"]
    ]

    /// Each value is registered under a key of the test's own: registering writes no file.
    @Test(arguments: values.keys.sorted() + ["missing"])
    func inMemorySettingsReadAsUserDefaultsDoes(name: String) {
        let key = "SettingsStorageTests.\(UUID().uuidString)"
        let userDefaults = UserDefaults.standard
        let inMemory = InMemorySettingsStorage()
        if let value = Self.values[name] {
            userDefaults.register(defaults: [key: value])
            inMemory.set(value, forKey: key)
        }
        #expect(Readings(of: key, in: inMemory) == Readings(of: key, in: userDefaults))
    }

    /// Readers that were only extension methods would skip `UserDefaults`' own, and read "YES" with a plain cast.
    @Test func aLaunchArgumentTurnsASettingOn() {
        let key = "SettingsStorageTests.\(UUID().uuidString)"
        UserDefaults.standard.register(defaults: [key: "YES"])
        let storage: any SettingsStorage = UserDefaults.standard
        #expect(storage.bool(forKey: key))
    }

    @Test func aSettingIsReplacedAndRemoved() {
        let storage = InMemorySettingsStorage()
        storage.set("list", forKey: "viewMode")
        storage.set("grid", forKey: "viewMode")
        #expect(storage.string(forKey: "viewMode") == "grid")
        storage.removeObject(forKey: "viewMode")
        #expect(storage.object(forKey: "viewMode") == nil)
        storage.set("list", forKey: "viewMode")
        storage.set(nil, forKey: "viewMode")
        #expect(storage.object(forKey: "viewMode") == nil)
    }

    @Test func inMemorySettingsStayInTheirOwnObject() {
        let key = "SettingsStorageTests.\(UUID().uuidString)"
        let storage = InMemorySettingsStorage()
        storage.set(true, forKey: key)
        #expect(storage.bool(forKey: key))
        #expect(!InMemorySettingsStorage().bool(forKey: key))
        #expect(UserDefaults.standard.object(forKey: key) == nil)
    }
}

/// What every typed reader answers for one key.
private struct Readings: Equatable {
    let string: String?
    let bool: Bool
    let double: Double
    let array: [String]?
    let data: Data?

    init(of key: String, in storage: any SettingsStorage) {
        string = storage.string(forKey: key)
        bool = storage.bool(forKey: key)
        double = storage.double(forKey: key)
        array = storage.array(forKey: key) as? [String]
        data = storage.data(forKey: key)
    }
}
