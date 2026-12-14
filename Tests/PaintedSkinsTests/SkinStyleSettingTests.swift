import Foundation
import SwiftUI
import Testing
@testable import PaintedSkins
#if os(macOS)
import AppKit
#endif

@MainActor
struct SkinStyleSettingTests {
    /// Defaults of their own, so a test never reads or changes the app's.
    private func defaults() throws -> UserDefaults {
        let name = "SkinStyleSettingTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func theAppSettingIsTheKeyTheAppsAlreadyUse() {
        #expect(SkinStyleSetting.app == SkinStyleSetting(key: "style", standard: .painted))
    }

    @Test func aStyleNeverChosenIsTheStandardOne() throws {
        let defaults = try defaults()
        #expect(SkinStyleSetting.app.style(in: defaults) == .painted)
        #expect(SkinStyleSetting(key: "boardStyle", standard: .flat).style(in: defaults) == .flat)
    }

    @Test func theChosenStyleIsReadFromTheAppsKey() throws {
        let defaults = try defaults()
        defaults.set(SkinStyle.flat.rawValue, forKey: "boardStyle")
        #expect(SkinStyleSetting(key: "boardStyle").style(in: defaults) == .flat)
        #expect(SkinStyleSetting.app.style(in: defaults) == .painted)
        defaults.set("sepia", forKey: "style")
        #expect(SkinStyleSetting.app.style(in: defaults) == .painted)
    }

    @Test func styleIsOfferedOnlyWhenAPaintedSkinsArtIsAllThere() throws {
        let complete = try TestArt()
        defer { complete.remove() }
        #expect(SkinCatalog().offersStyle(in: SkinArt(folder: complete.folder)))
        #expect(!SkinCatalog(extraPieces: ["icon"]).offersStyle(in: SkinArt(folder: complete.folder)))
    }

    @Test func theAppsReaderUsesTheSettingsKeyAndStandardStyle() throws {
        let defaults = try defaults()
        let reader = AppStorage(SkinStyleSetting(key: "boardStyle", standard: .flat), store: defaults)
        #expect(reader.wrappedValue == .flat)
        defaults.set(SkinStyle.painted.rawValue, forKey: "boardStyle")
        #expect(reader.wrappedValue == .painted)
    }

    #if os(macOS)
    @Test func thePickerShowsOnlyWhenOffered() {
        let offered = NSHostingView(rootView: SkinStylePicker(isOffered: true).fixedSize()).fittingSize
        let hidden = NSHostingView(rootView: SkinStylePicker(isOffered: false).fixedSize()).fittingSize
        #expect(offered.width > 0)
        #expect(hidden == .zero)
    }

    #endif

    @Test func theCommandsBuild() {
        _ = SkinStyleCommands(SkinStyleSetting(key: "boardStyle"), isOffered: true).body
    }
}
