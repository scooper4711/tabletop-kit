@testable import AppNotices
import Foundation
import Testing

@Suite("The version in the About screen")
struct AppVersionTests {
    @Test("It names the version and the build")
    func versionAndBuild() {
        #expect(AppVersion.text(version: "1.5.0", build: "627") == "Version 1.5.0 (627)")
    }

    @Test("Without a build it names the version alone", arguments: [nil, ""] as [String?])
    func withoutBuild(build: String?) {
        #expect(AppVersion.text(version: "1.5.0", build: build) == "Version 1.5.0")
    }

    @Test("Without a version there is nothing to show", arguments: [nil, ""] as [String?])
    func withoutVersion(version: String?) {
        #expect(AppVersion.text(version: version, build: "627") == nil)
    }

    @Test("It reads both from the app's bundle")
    func bundle() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).bundle")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let keys = ["CFBundleShortVersionString": "1.5.0", "CFBundleVersion": "627"]
        try PropertyListEncoder().encode(keys).write(to: folder.appendingPathComponent("Info.plist"))
        let bundle = try #require(Bundle(url: folder))
        #expect(AppVersion.text(of: bundle) == "Version 1.5.0 (627)")
    }
}
