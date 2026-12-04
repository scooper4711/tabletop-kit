import Testing
@testable import OrganizedPlay

struct SocietyCampaignTests {
    @Test(arguments: [("PFS2", SocietyCampaign.pathfinder2), (" sfs1 ", .starfinder1), ("PFS1", .pathfinder1),
                      ("SFS2", .starfinder2)])
    func readsWarhornsCodes(code: String, campaign: SocietyCampaign) {
        #expect(SocietyCampaign(code: code) == campaign)
        #expect(campaign.shortName == code.trimmingCharacters(in: .whitespaces).uppercased())
    }

    @Test func anUnknownCodeIsNoCampaign() {
        #expect(SocietyCampaign(code: "DDAL") == nil)
    }

    @Test func listsTheSecondEditionsFirst() {
        let sorted = SocietyCampaign.allCases.sorted { $0.sortOrder < $1.sortOrder }
        #expect(sorted == [.pathfinder2, .starfinder2, .pathfinder1, .starfinder1])
    }
}
