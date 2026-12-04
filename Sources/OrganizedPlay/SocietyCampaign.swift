import Foundation

/// An Organized Play campaign. Not called `Campaign`: both apps already have a model of that name.
public enum SocietyCampaign: String, Hashable, Codable, Sendable, CaseIterable {
    case pathfinder1
    case pathfinder2
    case starfinder1
    case starfinder2

    /// The campaign with this code, as Warhorn and paizo.com write it ("PFS2", "SFS1", …), ignoring case.
    public init?(code: String) {
        let code = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard let campaign = Self.allCases.first(where: { $0.shortName == code }) else { return nil }
        self = campaign
    }

    /// The code Warhorn gives the campaign.
    public var shortName: String {
        switch self {
        case .pathfinder1: "PFS1"
        case .pathfinder2: "PFS2"
        case .starfinder1: "SFS1"
        case .starfinder2: "SFS2"
        }
    }

    /// The order campaigns are listed in: the second editions first.
    public var sortOrder: Int {
        switch self {
        case .pathfinder2: 0
        case .starfinder2: 1
        case .pathfinder1: 2
        case .starfinder1: 3
        }
    }
}
