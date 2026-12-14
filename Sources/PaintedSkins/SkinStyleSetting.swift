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
        _style = AppStorage(wrappedValue: setting.standard, setting.key)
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

#if os(macOS)
/// Style in the Mac's View menu, after the sidebar's items.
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
#endif
