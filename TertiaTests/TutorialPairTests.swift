import Testing
@testable import Tertia

@Suite("Predicting a third card")
struct TutorialPairTests {
    @Test("Any pair of distinct standard cards determines a valid third card")
    func completion() {
        let deck = SetGame.standardDeck()
        for (index, first) in deck.enumerated() {
            for second in deck.dropFirst(index + 1) {
                let prediction = TutorialPair(first: first, second: second).requiredCard
                #expect(explain([first, second, prediction]).isSet)
            }
        }
    }
}
