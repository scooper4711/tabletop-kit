import Foundation

/// Finds the resource bundle SwiftPM makes for one of the kit's modules, wherever the app or the tests put it.
///
/// Not `Bundle.module`, which stops the app when the bundle is missing.
public enum PackageBundle {
    /// The module's resource bundle, or nil where the app didn't ship it: on the Mac its build must copy the
    /// `*.bundle` folders into `Contents/Resources`. `code` is a class of that module.
    public static func find(_ module: String, besideCodeOf code: AnyClass) -> Bundle? {
        find(module, in: places(besideCodeOf: code))
    }

    /// The first of the bundle's names found in one of the places. As a dependency it takes the package's identity,
    /// as the root package (the kit's own tests) its name.
    static func find(_ module: String, in places: [URL]) -> Bundle? {
        for place in places {
            for package in ["tabletop-kit", "TabletopKit"] {
                let url = place.appendingPathComponent("\(package)_\(module).bundle")
                if let bundle = Bundle(url: url) { return bundle }
            }
        }
        return nil
    }

    /// Where SwiftPM's own accessor looks (an app's resources, a framework's, a command-line tool's folder), and the
    /// folder of the bundle holding the code, where `swift test` puts it.
    private static func places(besideCodeOf code: AnyClass) -> [URL] {
        let bundle = Bundle(for: code)
        return [Bundle.main.resourceURL, bundle.resourceURL, Bundle.main.bundleURL,
                bundle.bundleURL.deletingLastPathComponent()].compactMap { $0 }
    }
}
