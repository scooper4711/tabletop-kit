/// What sort of creature one is, for the icon that stands in when it has no art: a dragon, an undead, a beast.
///
/// The names are stored in Field Guide's catalog, so one never changes once released. New ones may come: an app that
/// doesn't know a name treats the creature as one without a family.
public enum CreatureFamily: String, Codable, CaseIterable, Sendable {
    case undead, construct, fiend, celestial, dragon, monitor, elemental, fey, ooze, aberration, plant, spirit, beast,
         humanoid, hazard

    /// The family a creature's traits put it in, whatever their case; nil when none says what it is.
    public init?(traits: some Sequence<String>) {
        let traits = Set(traits.map { $0.lowercased() })
        guard let match = Self.traitsInOrder.first(where: { !traits.isDisjoint(with: $0.traits) }) else { return nil }
        self = match.family
    }

    /// The families with the traits that lead to them. A creature can have the traits of several, and the first wins:
    /// an undead dragon is undead. A family stands here again further down for traits that count only when nothing
    /// better fits: people from the Plane of Shadow have the shadow trait and are humanoids, not spirits.
    static let traitsInOrder: [(family: CreatureFamily, traits: Set<String>)] = [
        (.undead, ["undead", "zombie"]),
        (.construct, ["construct"]),
        (.fiend, ["fiend", "demon", "asura", "rakshasa"]),
        (.celestial, ["celestial"]),
        (.dragon, ["dragon"]),
        (.monitor, ["monitor", "protean"]),
        (.elemental, ["elemental", "genie"]),
        (.fey, ["fey", "sprite", "gremlin"]),
        (.ooze, ["ooze"]),
        (.aberration, ["aberration"]),
        (.plant, ["plant", "fungus"]),
        (.spirit, ["spirit", "kami", "phantom", "shade"]),
        (.beast, ["beast", "animal"]),
        (.humanoid, ["humanoid", "giant", "troll", "human", "orc", "elf", "dwarf", "halfling", "nephilim", "formian",
                     "jinsul", "elindrian"]),
        (.spirit, ["dream", "shadow", "ethereal", "incorporeal", "illusion", "astral", "petitioner"]),
        (.construct, ["robot", "tech"]),
        // The Swarm of Starfinder (kucharn) and other strange beings the rules put in no family.
        (.aberration, ["kucharn", "spectra", "siktempora", "drift"])
    ]
}

extension BestiaryIndexEntry {
    /// The entry's family: every hazard is one of its own, and a creature goes by its traits.
    public var family: CreatureFamily? {
        kind == .hazard ? .hazard : CreatureFamily(traits: traits.traits)
    }
}
