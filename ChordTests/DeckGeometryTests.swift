import simd
import Testing
@testable import Chord

struct DeckGeometryTests {
    private func edges(of key: Key) -> (low: SIMD2<Float>, high: SIMD2<Float>) {
        let center = DeckGeometry.center(of: key)
        let half = DeckGeometry.size(of: key) / 2
        return (center - half, center + half)
    }

    @Test func theKeysAreAsWideAsTheDisplay() {
        #expect(abs(edges(of: .display).low.x - edges(of: .previous).low.x) < 0.01)
        #expect(abs(edges(of: .display).high.x - edges(of: .next).high.x) < 0.01)
    }

    @Test func everythingIsEquallyFarApart() {
        #expect(abs(edges(of: .play).low.x - edges(of: .previous).high.x - DeckGeometry.keySpacing) < 0.01)
        #expect(abs(edges(of: .next).low.x - edges(of: .play).high.x - DeckGeometry.keySpacing) < 0.01)
        #expect(abs(edges(of: .display).low.y - edges(of: .play).high.y - DeckGeometry.keySpacing) < 0.01)
    }

    @Test func itSitsInTheMiddleOfTheBlock() {
        #expect(abs(edges(of: .previous).low.x + edges(of: .next).high.x) < 0.01)
        #expect(abs(edges(of: .play).low.y + edges(of: .display).high.y) < 0.01)
    }

    @Test(arguments: Key.allCases) func aPointOnAKeyFindsIt(key: Key) {
        let (low, high) = edges(of: key)
        #expect(DeckGeometry.key(at: DeckGeometry.center(of: key)) == key)
        #expect(DeckGeometry.key(at: low + 0.1) == key)
        #expect(DeckGeometry.key(at: high + 0.1) == nil)
    }

    @Test func everyKeySitsInItsHoleInItsOwnWay() {
        let offsets = Key.allCases.map(DeckGeometry.offset)
        #expect(offsets.allSatisfy { abs($0).max() < 0.1 })
        #expect(Set(offsets).count == Key.allCases.count)
        #expect(Set(Key.allCases.map(DeckGeometry.tilt)).count == Key.allCases.count)
    }
}
