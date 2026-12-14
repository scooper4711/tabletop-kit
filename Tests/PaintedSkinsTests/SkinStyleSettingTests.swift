import Foundation
import Testing
@testable import PaintedSkins
#if os(macOS)
import AppKit
import SwiftUI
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

    #if os(macOS)
    @Test func thePickerShowsOnlyWhenOffered() {
        let offered = NSHostingView(rootView: SkinStylePicker(isOffered: true).fixedSize()).fittingSize
        let hidden = NSHostingView(rootView: SkinStylePicker(isOffered: false).fixedSize()).fittingSize
        #expect(offered.width > 0)
        #expect(hidden == .zero)
    }

    @Test func theCommandsBuild() {
        _ = SkinStyleCommands(SkinStyleSetting(key: "boardStyle"), isOffered: true).body
    }
    #endif
}
