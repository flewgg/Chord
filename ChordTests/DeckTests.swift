import Foundation
import Testing
@testable import Chord

@MainActor
struct DeckTests {
    private let deck = Deck(record: .grape)

    init() { deck.player.isPlaying = false }

    private func settle(from start: TimeInterval) -> TimeInterval {
        var time = start
        while deck.isMoving, time < start + 10 {
            time += 1.0 / 60
            _ = deck.advance(to: time)
        }
        return time
    }

    private func travel(of key: Key) -> Float { deck.motions[key.rawValue].travel }
    private func glow(of key: Key) -> Float { deck.motions[key.rawValue].glow }

    @Test func aHeldKeyGoesAllTheWayDownAndStaysThere() {
        deck.press(.play, at: 0)
        _ = settle(from: 0)
        #expect(travel(of: .play) == KeyMotion.fullTravel)
        #expect(travel(of: .next) == 0)
        #expect(travel(of: .display) == 0)
    }

    /// The first frame after a press comes up to a sixtieth of a second later, and must not be wasted.
    @Test func theFirstFrameAlreadyShowsThePress() {
        deck.press(.next, at: 5)
        #expect(deck.advance(to: 5 + 1.0 / 60))
        #expect(travel(of: .next) > 0.4 * KeyMotion.fullTravel)
        #expect(glow(of: .next) == 1)
        _ = deck.advance(to: 5 + 2.0 / 60)
        #expect(travel(of: .next) > 0.9 * KeyMotion.fullTravel)
    }

    /// So that a quick tap can still be seen.
    @Test func keysStayLitForAMomentAfterTheyAreLetGo() {
        deck.press(.play, at: 0)
        var time = settle(from: 0)
        #expect(glow(of: .play) == 1)
        deck.release(.play, at: time)
        for _ in 0..<8 {
            time += 1.0 / 60
            _ = deck.advance(to: time)
        }
        #expect(travel(of: .play) < 0.1)
        #expect(glow(of: .play) > 0.2)
        _ = settle(from: time)
        #expect(glow(of: .play) == 0)
    }

    /// Only then can the block stop being drawn.
    @Test func everythingComesToRestWhenItIsPaused() {
        deck.player.isPlaying = true
        for frame in 1...60 { _ = deck.advance(to: Double(frame) / 60) }
        #expect(deck.isMoving)
        deck.player.isPlaying = false
        let end = settle(from: 1)
        #expect(!deck.isMoving)
        #expect(!deck.advance(to: end + 1))
    }

    @Test func theDisplayTakesItsTimeBetweenPictures() {
        deck.player.isPlaying = true
        let changes = (1...120).filter { deck.advance(to: Double($0) / 120) }
        #expect((28...31).contains(changes.count))
    }
}
