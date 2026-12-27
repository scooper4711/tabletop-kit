/// What sort of creature one is, for the icon that stands in when it has no art: a dragon, an undead, a beast.
///
/// Some families are part of a broader one: a troll is a humanoid too.
///
/// The names are stored in Field Guide's catalog, so one never changes once released. New ones may come, so what stores
/// a family stores its broader one's name too, and reads them with `init(firstKnownOf:)`. It isn't `Codable`: decoding
/// a name an app doesn't know would throw, and lose the whole entry with it.
public enum CreatureFamily: String, CaseIterable, Sendable {
    case undead, construct, fiend, celestial, dragon, monitor, elemental, fey, ooze, aberration, plant, spirit, beast,
         humanoid, hazard

    // Part of a broader family.
    case troll, giant, hag, goblin, kobold, orc, elf, dwarf
    case vampire, mummy, ghost, skeleton, zombie
    case werecreature, swarm, dinosaur

    /// The narrowest family a creature's traits put it in, whatever their case; nil when none says what it is.
    public init?(traits: some Sequence<String>) {
        let traits = Set(traits.map { $0.lowercased() })
        guard let match = Self.traitsInOrder.first(where: { !traits.isDisjoint(with: $0.traits) }) else { return nil }
        let narrower = Self.narrowerInOrder[match.family] ?? []
        self = narrower.first { traits.contains($0.rawValue) } ?? match.family
    }

    /// The family stored under these names, from narrow to broad: the first one this app knows, or nil when it knows
    /// none of them.
    public init?(firstKnownOf names: [String]) {
        guard let known = names.lazy.compactMap(Self.init(rawValue:)).first else { return nil }
        self = known
    }

    /// The family this one is part of: a troll's is the humanoids. Nil for a broad family.
    public var broader: CreatureFamily? {
        Self.narrowerInOrder.first { $0.value.contains(self) }?.key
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

    /// The narrower families, each named as its trait. They count only inside the broader one, so an undead orc is
    /// undead. Here too the first wins: every troll is also a giant.
    static let narrowerInOrder: [CreatureFamily: [CreatureFamily]] = [
        .humanoid: [.troll, .giant, .hag, .goblin, .kobold, .orc, .elf, .dwarf],
        .undead: [.vampire, .mummy, .ghost, .skeleton, .zombie],
        .beast: [.werecreature, .swarm, .dinosaur]
    ]
}

extension BestiaryIndexEntry {
    /// The entry's family: every hazard is one of its own, and a creature goes by its traits.
    public var family: CreatureFamily? {
        kind == .hazard ? .hazard : CreatureFamily(traits: traits.traits)
    }
}
