import Foundation
import Testing
@testable import OrganizedPlay

struct WarhornScenarioTests {
    @Test func aScenarioBecomesAnAdventure() throws {
        let listed = Listed(
            name: "PFS2 6-04: An Enkindled Carnival", levels: [3, 6], tags: ["Metaplot"],
            cover: "https://cdn.paizo.com/cover.jpg")
        let adventure = try #require(try listed.adventure())
        #expect(adventure.title == "#6-04: An Enkindled Carnival")
        #expect(adventure.code == "#6-04")
        #expect(adventure.campaign == .pathfinder2)
        #expect(adventure.levelRange == 3...6)
        #expect(!adventure.isRepeatable)
        #expect(adventure.coverArt == URL(string: "https://cdn.paizo.com/cover.jpg"))
    }

    @Test func aCoverKeptOutsidePaizosServersIsLeftOut() throws {
        let listed = Listed(name: "PFS2 6-04: An Enkindled Carnival", cover: "https://i.imgur.com/cover.png")
        #expect(try #require(try listed.adventure()).coverArt == nil)
    }

    @Test func aRepeatableTagMakesItRepeatable() throws {
        let quest = Listed(name: "PFS2 Quest (Series 2) #14: The Swordlord’s Challenge", tags: ["repeatable"])
        #expect(try #require(try quest.adventure()).isRepeatable)
    }

    @Test(arguments: [
        ("PF2 Bounty 10: Hillcross Roundup", "Bounty #10: Hillcross Roundup"),
        ("PFS2 Quest (Series 2) #14: The Swordlord’s Challenge", "Quest (Series 2) #14: The Swordlord’s Challenge"),
        ("PFS2 Intro 1: The Second Confirmation", "Intro #1: The Second Confirmation"),
        ("SF1 One-Shot #1: Band on the Run", "One-Shot #1: Band on the Run"),
        ("PFS Special: Ruins of Bonekeep, Level 1: The Silent Grave",
         "Special: Ruins of Bonekeep, Level 1: The Silent Grave"),
        ("PFS1 4-EX: Day of the Demon", "#4-EX: Day of the Demon"),
        ("SFS1 1-16: Dreaming of the Future", "#1-16: Dreaming of the Future"),
        ("Pathfinder Beginner Box: Secrets of the Unlit Star", "Pathfinder Beginner Box: Secrets of the Unlit Star")
    ])
    func spellsTitlesTheWayPaizoDoes(name: String, title: String) {
        #expect(PublishedAdventure.title(fromWarhornName: name) == title)
    }

    @Test(arguments: [
        ("#6-04: An Enkindled Carnival", "#6-04"),
        ("#7-01: Intro: Year of Battle's Spark", "#7-01"),
        ("Bounty #10: Hillcross Roundup", "Bounty #10"),
        ("Quest (Series 2) #14: The Swordlord’s Challenge", "Quest (Series 2) #14"),
        ("Special: Ruins of Bonekeep, Level 1: The Silent Grave", ""),
        ("Pathfinder Beginner Box", "")
    ])
    func theCodeIsTheNumberedPartBeforeTheColon(title: String, code: String) {
        #expect(PublishedAdventure(campaign: .pathfinder2, title: title).code == code)
    }

    @Test(arguments: [
        Listed(name: "PFS 6-04: Beacon Below - subtier 7-8", isCustom: true),
        Listed(name: "DDAL-DRW-09 Vile Bounty", campaign: "DDAL"),
        Listed(name: "#6-04 Bacon Below", campaign: nil),
        Listed(name: "PFS2: Scenario Pending"),
        Listed(name: "SFS2 Infinite Scenario (L1-2)", campaign: "SFS2")
    ])
    func leavesOutWhatPaizoDidNotPublish(listed: Listed) throws {
        #expect(try listed.adventure() == nil)
    }

    @Test(arguments: [([5, nil], 5...5), ([nil, 3], 3...3), ([6, 2], 2...6)] as [([Int?], ClosedRange<Int>)])
    func readsLevelsEvenWhenOnlyOneIsGiven(levels: [Int?], range: ClosedRange<Int>) throws {
        #expect(try #require(try Listed(name: "PFS2 1-00: A", levels: levels).adventure()).levelRange == range)
    }

    @Test(arguments: [[nil, nil], [0, 0]] as [[Int?]])
    func noLevelsMeansNoRange(levels: [Int?]) throws {
        #expect(try #require(try Listed(name: "PFS2 1-00: A", levels: levels).adventure()).levelRange == nil)
    }

    @Test func anAnswerWithErrorsFailsWithWarhornsReason() {
        let reply = Data(#"{"errors":[{"message":"Query has complexity of 6505"}]}"#.utf8)
        #expect(throws: CatalogError(operation: WarhornCatalog.operation, reason: "Query has complexity of 6505")) {
            try WarhornPage(reply: reply)
        }
        #expect(throws: CatalogError.self) { try WarhornPage(reply: Data("<html>".utf8)) }
        #expect(throws: CatalogError.self) { try WarhornPage(reply: Data("{}".utf8)) }
    }
}

struct CoverHostTests {
    @Test(arguments: [
        "https://cdn.paizo.com/a.jpg", "https://paizo.com/a.jpg",
        "https://cdn11.bigcommerce.com/s-e0sdfpgiwh/images/a.jpg",
        "https://paizo-images.s3-us-west-2.amazonaws.com/a.jpg",
        "https://paizo-images.s3.us-west-2.amazonaws.com/a.jpg",
        "https://paizo.s3-us-west-2.amazonaws.com/a.jpg", "https://PAIZO.s3.us-west-2.amazonaws.com/a.jpg",
        "https://s3-us-west-2.amazonaws.com/paizo-images/covers/a.jpg"
    ])
    func allowsPaizosServers(address: String) throws {
        #expect(CoverHost.isAllowed(try #require(URL(string: address))))
    }

    @Test(arguments: [
        "http://cdn.paizo.com/a.jpg", "https://i.imgur.com/a.jpg", "https://notpaizo.com/a.jpg",
        "https://cdn11.bigcommerce.com/s-other/a.jpg", "https://evil.s3.amazonaws.com/a.jpg",
        "https://paizo-images-evil.s3-us-west-2.amazonaws.com/a.jpg", "https://paizo.s3.us-east-1.amazonaws.com/a.jpg",
        "https://s3-us-west-2.amazonaws.com/other-bucket/a.jpg", "https://s3-us-west-2.amazonaws.com/paizo-images",
        "http://paizo-images.s3-us-west-2.amazonaws.com/a.jpg"
    ])
    func refusesEveryoneElse(address: String) throws {
        #expect(!CoverHost.isAllowed(try #require(URL(string: address))))
    }

    @Test(arguments: [
        "https://warhorn.imgix.net/a.jpg", "https://warhorn-uploads.s3.amazonaws.com/a.jpg",
        "https://warhorn-prod.s3.us-east-1.amazonaws.com/a.jpg"
    ])
    func refusesWarhornHostsSinceWarhornKeepsNoCovers(address: String) throws {
        #expect(!CoverHost.isAllowed(try #require(URL(string: address))))
    }

    @Test(arguments: [
        "https://cdn11.bigcommerce.com/s-e0sdfpgiwh/../s-other/a.jpg",
        "https://cdn11.bigcommerce.com/s-e0sdfpgiwh/./a.jpg",
        "https://cdn11.bigcommerce.com/s-e0sdfpgiwh/%2e%2e/s-other/a.jpg",
        "https://cdn11.bigcommerce.com/s-e0sdfpgiwh/%2E%2E/s-other/a.jpg",
        "https://cdn11.bigcommerce.com/s-e0sdfpgiwh/.%2e/s-other/a.jpg",
        "https://s3-us-west-2.amazonaws.com/paizo-images/../other-bucket/a.jpg",
        "https://s3-us-west-2.amazonaws.com/paizo-images/%2e%2e/other-bucket/a.jpg",
        "https://cdn11.bigcommerce.com/s-e0sdfpgiwh/..%2fs-other/a.jpg",
        "https://cdn11.bigcommerce.com/s-e0sdfpgiwh/%2e%2e%2Fs-other/a.jpg",
        "https://cdn11.bigcommerce.com/s-e0sdfpgiwh/..%5Cs-other/a.jpg",
        // An escape that isn't UTF-8 stops the whole path decoding: refused, so it can't hide the ..%2f beside it.
        "https://cdn11.bigcommerce.com/s-e0sdfpgiwh/..%2fs-other/%FF.jpg"
    ])
    func refusesPathsThatStepOutOfPaizosFolder(address: String) throws {
        #expect(!CoverHost.isAllowed(try #require(URL(string: address))))
    }

    @Test func refusesABackslashBeforeTheDots() throws {
        // URL(string:) doesn't take a bare backslash; URLComponents encodes it, as Foundation sends it: ..%5C
        var components = URLComponents(string: "https://cdn11.bigcommerce.com")
        components?.path = "/s-e0sdfpgiwh/..\\s-other/a.jpg"
        #expect(!CoverHost.isAllowed(try #require(components?.url)))
    }

    @Test(arguments: [
        "https://cdn11.bigcommerce.com/s-e0sdfpgiwh/images/..a.b..jpg",
        "https://cdn11.bigcommerce.com/s-e0sdfpgiwh/%252e%252e/a.jpg"
    ])
    func keepsNamesThatOnlyContainDots(address: String) throws {
        #expect(CoverHost.isAllowed(try #require(URL(string: address))))
    }
}
