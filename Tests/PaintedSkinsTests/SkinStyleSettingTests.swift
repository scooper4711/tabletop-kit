import Foundation
import SwiftUI
import Testing
@testable import PaintedSkins
#if os(macOS)
import AppKit
#endif

@MainActor
struct SkinStyleSettingTests {
    /// A key of the test's own, so a test never reads or changes the app's setting.
    private let key = "SkinStyleSettingTests.\(UUID().uuidString)"

    /// Registered rather than set: `AppStorage` needs real `UserDefaults`, and one that is written to leaves a file
    /// in `~/Library/Preferences` that nothing deletes.
    private func choose(_ style: String) {
        UserDefaults.standard.register(defaults: [key: style])
    }

    @Test func theAppSettingIsTheKeyTheAppsAlreadyUse() {
        #expect(SkinStyleSetting.app == SkinStyleSetting(key: "style", standard: .painted))
    }

    @Test func aStyleNeverChosenIsTheStandardOne() {
        #expect(SkinStyleSetting(key: key).style() == .painted)
        #expect(SkinStyleSetting(key: key, standard: .flat).style() == .flat)
    }

    @Test func theChosenStyleIsReadFromTheSettingsKey() {
        choose(SkinStyle.flat.rawValue)
        #expect(SkinStyleSetting(key: key).style() == .flat)
        #expect(SkinStyleSetting(key: key + ".other").style() == .painted)
        choose("sepia")
        #expect(SkinStyleSetting(key: key).style() == .painted)
    }

    @Test func styleIsOfferedOnlyWhenAPaintedSkinsArtIsAllThere() throws {
        let complete = try TestArt()
        defer { complete.remove() }
        #expect(SkinCatalog().offersStyle(in: SkinArt(folder: complete.folder)))
        #expect(!SkinCatalog(extraPieces: ["icon"]).offersStyle(in: SkinArt(folder: complete.folder)))
    }

    @Test func theAppsReaderUsesTheSettingsKeyAndStandardStyle() {
        let reader = AppStorage(SkinStyleSetting(key: key, standard: .flat), store: .standard)
        #expect(reader.wrappedValue == .flat)
        choose(SkinStyle.painted.rawValue)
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
