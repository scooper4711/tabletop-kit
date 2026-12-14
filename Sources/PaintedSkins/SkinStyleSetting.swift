import SwiftUI

/// Where an app keeps its Style choice, Painted or Flat: one setting for the whole app (tabletop-kit#191).
public struct SkinStyleSetting: Sendable, Equatable {
    /// The `UserDefaults` key the choice is kept under.
    public let key: String
    /// The style before the user chooses one.
    public let standard: SkinStyle

    public init(key: String, standard: SkinStyle = .painted) {
        self.key = key
        self.standard = standard
    }

    /// "style", Painted until chosen: the key Field Guide and Chronicle Keeper keep it under.
    public static let app = SkinStyleSetting(key: "style")

    /// The style chosen in these defaults, or the standard one.
    public func style(in defaults: UserDefaults = .standard) -> SkinStyle {
        defaults.string(forKey: key).flatMap(SkinStyle.init(rawValue:)) ?? standard
    }
}

extension AppStorage where Value == SkinStyle {
    /// The app's Style choice, read under the setting's key with its standard style: what the app's skin reads and
    /// what `SkinStylePicker` shows, so the two never disagree. `@AppStorage(AppSkins.style) private var style`.
    public init(_ setting: SkinStyleSetting, store: UserDefaults? = nil) {
        self.init(wrappedValue: setting.standard, setting.key, store: store)
    }
}

extension SkinCatalog {
    /// Whether an app offers the Style setting: when a painted skin's art is all there.
    @MainActor
    public func offersStyle(in art: SkinArt) -> Bool {
        !completeSkins(in: art).isEmpty
    }
}

/// The Style setting: a "Style" menu of Painted and Flat, for the Mac's View menu (`SkinStyleCommands`) and the
/// app's ⋯ or settings menu on iPad and iPhone. Nothing when the app doesn't offer it.
public struct SkinStylePicker: View {
    let isOffered: Bool
    @AppStorage private var style: SkinStyle

    /// - Parameters:
    ///   - setting: Where the app keeps the choice.
    ///   - isOffered: Whether a painted skin's art is all there (`SkinCatalog.offersStyle(in:)`).
    public init(_ setting: SkinStyleSetting = .app, isOffered: Bool) {
        self.isOffered = isOffered
        _style = AppStorage(setting)
    }

    public var body: some View {
        if isOffered {
            Picker("Style", selection: $style) {
                ForEach(SkinStyle.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.menu)
        }
    }
}

/// Style in the View menu, after the sidebar's items: on the Mac, and in an iPad's menu bar where the app wants it.
public struct SkinStyleCommands: Commands {
    let setting: SkinStyleSetting
    let isOffered: Bool

    public init(_ setting: SkinStyleSetting = .app, isOffered: Bool) {
        self.setting = setting
        self.isOffered = isOffered
    }

    public var body: some Commands {
        CommandGroup(after: .sidebar) {
            SkinStylePicker(setting, isOffered: isOffered)
        }
    }
}
