import Bestiary
import Testing
@testable import BattleCards

@Suite("A card's lines")
struct CardContentTests {
    @Test("Notes after AC and HP get one pair of parentheses")
    func notesAfterDefenses() {
        var details = DefenseDetails()
        details.armorClass = "(22 with shed scales)"
        details.hitPoints = "regeneration 2"
        var creature = Creature(key: "test", name: "Test Ogre", game: .pathfinder)
        creature.defenses = Defenses(armorClass: 24, fortitude: 9, reflex: 9, will: 7, hitPoints: 47, details: details)
        let content = CardContent(presenter: StatBlockPresenter(creature: creature))
        #expect(content.defense.flatMap(\.segments).contains(.text(" (22 with shed scales)")))
        #expect(content.hitPoints.contains(.text(" (regeneration 2)")))
    }
}
