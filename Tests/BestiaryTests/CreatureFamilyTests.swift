import Bestiary
import Testing

@Suite("The family a creature belongs to")
struct CreatureFamilyTests {
    /// Field Guide's catalog stores these names, so a renamed one would lose its icon there.
    @Test("The stored names stay as they are")
    func keepsItsNames() {
        #expect(CreatureFamily.allCases.map(\.rawValue) == [
            "undead", "construct", "fiend", "celestial", "dragon", "monitor", "elemental", "fey", "ooze",
            "aberration", "plant", "spirit", "beast", "humanoid", "hazard"
        ])
    }

    @Test("One trait is enough", arguments: [
        ("zombie", CreatureFamily.undead), ("construct", .construct), ("demon", .fiend), ("celestial", .celestial),
        ("dragon", .dragon), ("protean", .monitor), ("genie", .elemental), ("gremlin", .fey), ("ooze", .ooze),
        ("aberration", .aberration), ("fungus", .plant), ("kami", .spirit), ("animal", .beast), ("giant", .humanoid)
    ])
    func readsOneTrait(trait: String, family: CreatureFamily) {
        #expect(CreatureFamily(traits: ["amphibious", trait]) == family)
    }

    @Test("The first family wins, whatever the order of the traits", arguments: [
        (["dragon", "undead"], CreatureFamily.undead), (["humanoid", "beast"], .beast),
        (["humanoid", "fiend"], .fiend), (["animal", "plant"], .plant)
    ])
    func picksTheFirst(traits: [String], family: CreatureFamily) {
        #expect(CreatureFamily(traits: traits) == family)
        #expect(CreatureFamily(traits: traits.reversed()) == family)
    }

    @Test("Some traits count only when nothing better fits")
    func fallsBack() {
        #expect(CreatureFamily(traits: ["shadow"]) == .spirit)
        #expect(CreatureFamily(traits: ["shadow", "humanoid"]) == .humanoid)
        #expect(CreatureFamily(traits: ["tech"]) == .construct)
        #expect(CreatureFamily(traits: ["tech", "undead"]) == .undead)
        #expect(CreatureFamily(traits: ["kucharn"]) == .aberration)
    }

    @Test("Traits are read in any case, as Field Guide writes them with capitals")
    func ignoresCase() {
        #expect(CreatureFamily(traits: ["Wild Hunt", "Fey"]) == .fey)
    }

    @Test("Traits that don't say what a creature is give no family")
    func findsNone() {
        #expect(CreatureFamily(traits: ["evil", "puppet"]) == nil)
        #expect(CreatureFamily(traits: [String]()) == nil)
    }

    @Test("Every hazard is a hazard, and a creature in the index goes by its traits")
    func readsTheIndexEntry() {
        var creature = Creature(key: "test.creature", name: "Bone Drake", game: .pathfinder)
        creature.traits = TraitLine(rarity: "uncommon", size: "Large", traits: ["dragon", "undead"])
        #expect(BestiaryIndexEntry(creature: creature).family == .undead)
        creature.kind = .hazard
        #expect(BestiaryIndexEntry(creature: creature).family == .hazard)
    }
}
