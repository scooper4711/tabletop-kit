import SwiftUI

// A painted page built of the system's grouped `Form` or `List` (tabletop-kit#202, from Turnkeeper's #336).
//
// The app sets `\.skin` above the page, as for any painted view. `paintedPage()` (a sheet: `paintedSheet()`) on the
// `Form` or `List` itself, inside its `NavigationStack`, paints its ground, its sections as faces and, on iOS, its bar,
// and marks it as a painted page: the helpers (`PaintedControls.swift`) paint by `@PageSkin`, the skin of the page
// they are on, so a view that only inherits a skin, such as a sheet opened from a painted board, stays as it was.
// Attach the page's `.sheet`, `.alert` and `.confirmationDialog` after it, so that the system draws them. A painted
// look is always dark, as each face sets the color scheme its light ink needs. Flat, each helper returns what it was
// given.

/// What a painted page or sheet is built of, which decides where it is painted.
public enum PaintedPageContent: Sendable, CaseIterable {
    /// A grouped `Form`: painted on the iPad, the iPhone and the Mac, where its sections are the system's group boxes.
    case form
    /// A `List`: painted on the iPad and the iPhone. A Mac `List` has no section faces, so there it keeps the
    /// system's look, and its helpers are Flat.
    case list

    /// Whether it is painted on a platform.
    func isPainted(on platform: PaintedPlatform) -> Bool {
        self == .form || platform == .iOS
    }
}

/// The platforms whose painted pages differ.
enum PaintedPlatform {
    case iOS
    case macOS

    static var current: PaintedPlatform {
        #if os(iOS)
        .iOS
        #else
        .macOS
        #endif
    }
}

extension View {
    /// Paints a page's grouped `Form` (or, on iOS, its `List`) in the skin set above it: its ground, its sections as
    /// faces and, on iOS, its bar, with Starship's line under it. Helpers inside read the skin with `@PageSkin`.
    /// Flat, and a `List` on the Mac, as it is. A sheet its bar opens is attached to the page, not to the toolbar item,
    /// as `skinnedPage(bar:)` says.
    @_disfavoredOverload
    public func paintedPage(_ content: PaintedPageContent = .form) -> some View {
        modifier(PaintedScope(built: content, presentation: .page))
    }

    /// Paints a sheet's `Form` or `List` as `paintedPage(_:)` does, with the sheet's own background (a Mac sheet's
    /// buttons, an iPhone's edges) in the ground's color.
    @_disfavoredOverload
    public func paintedSheet(_ content: PaintedPageContent = .form) -> some View {
        modifier(PaintedScope(built: content, presentation: .sheet))
    }
}

extension EnvironmentValues {
    /// Whether a view is on a page or a sheet that `paintedPage(_:)` or `paintedSheet(_:)` paints.
    @Entry public var isOnPaintedPage = false
}

/// The skin of the painted page or sheet a view is on: nil in Flat, and where the skin is only inherited, as in a
/// sheet opened from a board that isn't painted itself. The painted pages' helpers paint by it, so they change nothing
/// there. `@PageSkin private var skin`.
@propertyWrapper
public struct PageSkin: DynamicProperty {
    @Environment(\.skin) private var skin
    @Environment(\.isOnPaintedPage) private var isOnPaintedPage

    public init() {}

    public var wrappedValue: Skin? {
        Self.resolve(skin, isOnPaintedPage: isOnPaintedPage)
    }

    /// The page's skin: the one in the environment on a painted page, unless it is Flat.
    static func resolve(_ skin: Skin, isOnPaintedPage: Bool) -> Skin? {
        isOnPaintedPage && skin.id != .flat ? skin : nil
    }
}

/// Hands its content the skin of the painted page it is on, as `@PageSkin` reads it, where there is no view to hold
/// a `@PageSkin`: a text field's prompt (`paintedPrompt(on:)`) in the view that paints the page, which is outside it,
/// or a row in a closure.
public struct PageSkinReader<Content: View>: View {
    private let content: (Skin?) -> Content
    @PageSkin private var skin

    public init(@ViewBuilder content: @escaping (Skin?) -> Content) {
        self.content = content
    }

    public var body: some View {
        content(skin)
    }
}

/// Where a painted form lies: a page, or a sheet with a ground of its own.
enum PaintedPresentation {
    case page
    case sheet
}

private struct PaintedScope: ViewModifier {
    let built: PaintedPageContent
    let presentation: PaintedPresentation
    @Environment(\.skin) private var skin

    func body(content view: Content) -> some View {
        if built.isPainted(on: .current), let ground = skin.face(.background), skin.face(.section) != nil {
            view
                .skinForm(.section)
                .modifier(PaintedPageBar())
                .modifier(SheetGround(color: presentation == .sheet ? ground.ground.color : nil))
                .environment(\.isOnPaintedPage, true)
                // Above the faces, so that a sheet inside one can come back to the device's appearance.
                .recordingDeviceColorScheme()
        } else {
            view
        }
    }
}

/// The skin's bar over a page or a sheet on iOS, with the title in it: a filled bar would cover a large title, which
/// lies in the page. A Mac's window toolbar may span a column of another look, and its sheets have no bar.
private struct PaintedPageBar: ViewModifier {
    @Environment(\.skin) private var skin

    func body(content: Content) -> some View {
        #if os(iOS)
        if let bar = skin.face(.bar) {
            content
                .navigationBarTitleDisplayMode(.inline)
                .toolbarBackground(bar.ground.color, for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
                .toolbarColorScheme(bar.colorScheme, for: .navigationBar)
                .overlay(alignment: .top) { PaintedLine() }
        } else {
            content
        }
        #else
        content
        #endif
    }
}

/// Starship's cyan line, along a bar's lower edge. It takes no room and no taps.
struct PaintedLine: View {
    @Environment(\.skin) private var skin

    var body: some View {
        if let line = skin.palette?.line {
            line.color.frame(height: 2).allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

/// What shows of a sheet around its form: the ground's color.
private struct SheetGround: ViewModifier {
    let color: Color?

    func body(content: Content) -> some View {
        if let color {
            content.presentationBackground(color)
        } else {
            content
        }
    }
}
