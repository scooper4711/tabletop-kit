import Foundation

/// The servers a cover may be loaded from: Paizo's own, and the places Paizo keeps its pictures (its buckets at
/// Amazon and its store's image host). Warhorn keeps no covers of its own: each scenario's cover address is typed in
/// and points wherever the picture already is. So an address elsewhere is left out rather than sending the player's
/// internet address to a server the privacy policy doesn't name.
public enum CoverHost {
    /// Whether the app may load a cover from this address.
    public static func isAllowed(_ url: URL) -> Bool {
        guard url.scheme == "https", let host = url.host()?.lowercased() else { return false }
        if host == "paizo.com" || host.hasSuffix(".paizo.com") || paizoBuckets.contains(host) { return true }
        guard let folder = paizoFolders[host] else { return false }
        return isInside(folder: folder, url)
    }

    /// Paizo's two image buckets at Amazon, in both of S3's host styles. Exact names, never a pattern: anyone can
    /// register a bucket whose name merely starts like these.
    static let paizoBuckets: Set<String> = [
        "paizo-images.s3-us-west-2.amazonaws.com", "paizo-images.s3.us-west-2.amazonaws.com",
        "paizo.s3-us-west-2.amazonaws.com", "paizo.s3.us-west-2.amazonaws.com"
    ]

    /// Hosts that serve many owners' pictures, each under its own first folder, with Paizo's folder on each:
    /// its store (store.paizo.com) on BigCommerce's image server, and its bucket addressed by path at Amazon.
    static let paizoFolders = [
        "cdn11.bigcommerce.com": "s-e0sdfpgiwh",
        "s3-us-west-2.amazonaws.com": "paizo-images"
    ]

    /// Whether the address stays inside the folder: it starts there and has no "." or ".." segment that could step
    /// out to another owner's folder. The whole path is decoded before it is split, on "/" and "\\", so an encoded
    /// slash or a backslash can't hide the dots; a path that doesn't decode is refused.
    private static func isInside(folder: String, _ url: URL) -> Bool {
        let path = url.path(percentEncoded: true)
        guard path.hasPrefix("/\(folder)/"), let decoded = path.removingPercentEncoding else { return false }
        return !decoded.split { $0 == "/" || $0 == "\\" }.contains { $0 == "." || $0 == ".." }
    }
}
