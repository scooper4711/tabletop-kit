import AppKit
@testable import AppNotices
import SwiftUI
import Testing

private let info = AboutInfo(
    appName: "Sample App",
    tagline: "An unofficial sample.",
    credits: ["Art by someone, used under a license.", "Text under the ORC License."],
    contactURL: URL(fileURLWithPath: "/contact")
)

struct AboutInfoTests {
    @Test func communityUseNoticeIsThePolicysWordingWithTheAppsName() {
        #expect(info.communityUseNotice == """
            Sample App uses trademarks and/or copyrights owned by Paizo Inc., used under Paizo's Community Use \
            Policy (paizo.com/licenses/communityuse). We are expressly prohibited from charging you to use or \
            access this content. Sample App is not published, endorsed, or specifically approved by Paizo. For \
            more information about Paizo Inc. and Paizo products, visit paizo.com.
            """)
    }

    @Test func trademarkNoticeIsTheCompatibilityLicensesLine() {
        #expect(AboutInfo.trademarkNotice
            == "Pathfinder and Starfinder are registered trademarks and copyrights of Paizo Inc.")
    }

    @Test func panelTextHasEveryParagraphInOrder() {
        let paragraphs = info.panelText.components(separatedBy: "\n\n")
        #expect(paragraphs == [
            "An unofficial sample.", info.communityUseNotice, AboutInfo.trademarkNotice,
            "Art by someone, used under a license.", "Text under the ORC License.", "Contact: file:///contact"
        ])
    }

    @Test func privacyPolicyIsNamedAfterTheContactAndKeptWithTheLicenses() {
        let linked = AboutInfo(appName: "Sample App", tagline: "", credits: [], contactURL: info.contactURL,
                               privacyURL: URL(fileURLWithPath: "/privacy"))
        #expect(linked.panelText.hasSuffix("Contact: file:///contact\n\nPrivacy policy: file:///privacy"))
        #expect(linked.licensed(by: URL(fileURLWithPath: "/missing")).privacyURL == linked.privacyURL)
        #expect(info.privacyURL == nil)
    }

    @Test func panelCreditsCarryThePanelText() {
        #expect(AboutPanel.credits(for: info).string == info.panelText)
    }

    @Test func licensesAreTheFoldersTextFilesTitledByName() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try "ORC text".write(to: folder.appendingPathComponent("ORC License.md"), atomically: true, encoding: .utf8)
        try "OGL text".write(to: folder.appendingPathComponent("Open Game License.txt"), atomically: true,
                             encoding: .utf8)
        try "not a license".write(to: folder.appendingPathComponent("logo.png"), atomically: true, encoding: .utf8)
        let licensed = info.licensed(by: folder)
        #expect(licensed.licenses.map(\.title) == ["Open Game License", "ORC License"])
        #expect(licensed.panelText.hasSuffix("OPEN GAME LICENSE\n\nOGL text\n\nORC LICENSE\n\nORC text"))
        #expect(LicenseText.all(in: folder.appendingPathComponent("missing")).isEmpty)
    }

    @Test func preparedLicensesAreThePlainTextsAndAreReadFirst() throws {
        let folder = try licenseFolder(files: ["ORC License.md": "# ORC\n\n**Bold** text"])
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(LicenseText.prepared(in: folder) == nil)
        try LicenseText.prepare(folder: folder)
        let prepared = try #require(LicenseText.prepared(in: folder))
        #expect(prepared == LicenseText.all(in: folder))
        #expect(prepared.first?.text.contains("**") == false)
        // The prepared file wins over the text files, which are then never parsed.
        try "changed".write(to: folder.appendingPathComponent("ORC License.md"), atomically: true, encoding: .utf8)
        #expect(info.licensed(by: folder).licenses == prepared)
    }

    @Test func unreadablePreparedFileFallsBackToTheTextFiles() throws {
        let folder = try licenseFolder(files: ["MIT.txt": "Permission", LicenseText.preparedFileName: "not JSON"])
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(LicenseText.bundled(in: folder) == [LicenseText(title: "MIT", text: "Permission")])
    }

    private func licenseFolder(files: [String: String]) throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (name, text) in files {
            try text.write(to: folder.appendingPathComponent(name), atomically: true, encoding: .utf8)
        }
        return folder
    }

    @MainActor
    @Test func licensePageRenders() {
        let page = LicensePage(license: LicenseText(title: "MIT", text: "Permission is hereby granted…"))
        #expect(ImageRenderer(content: page.frame(width: 400, height: 300)).cgImage != nil)
    }

    /// A test's own bundle has no version, so it is handed in. The line takes room only when there is one.
    @MainActor
    @Test func aboutViewShowsTheVersionWhenThereIsOne() throws {
        let heights = try ["Version 1.5.0 (627)", nil].map { version in
            let view = NSHostingView(rootView: AboutView(info: info, version: version).formStyle(.grouped)
                .frame(width: 500).fixedSize(horizontal: false, vertical: true))
            view.layoutSubtreeIfNeeded()
            return try #require(view.fittingSize.height > 0 ? view.fittingSize.height : nil)
        }
        #expect(heights[0] > heights[1])
    }

    @Test(arguments: [info, AboutInfo(appName: "Bare", tagline: "", credits: [], contactURL: AboutInfo.paizoURL),
                      AboutInfo(appName: "Licensed", tagline: "", credits: [], contactURL: AboutInfo.paizoURL,
                                licenses: [LicenseText(title: "MIT", text: "Permission")],
                                privacyURL: AboutInfo.paizoURL)])
    @MainActor
    func aboutSheetRenders(info: AboutInfo) {
        let sheet = AboutSheet(info: info).frame(width: 500, height: 700)
        #expect(ImageRenderer(content: sheet).cgImage != nil)
    }
}
