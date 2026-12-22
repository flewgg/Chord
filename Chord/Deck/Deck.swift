import Foundation

/// Everything on the deck that changes: its keys, and what the display shows.
final class Deck {
    /// The display draws this many pictures a second.
    private static let refreshInterval: TimeInterval = 1.0 / 30

    private(set) var motions = [KeyMotion](repeating: KeyMotion(), count: Key.allCases.count)
    var player: Player

    private var lastAdvance: TimeInterval?
    private var lastRefresh: TimeInterval = 0

    init(record: Finish) {
        player = Player(record: record)
    }

    var dots: Dots { Dots(showing: player) }

    var isMoving: Bool { player.isMoving || motions.contains(where: \.isMoving) }

    /// Time counts from the press itself, so that the first frame after it already shows the key on its way.
    func press(_ key: Key, at time: TimeInterval) {
        lastAdvance = lastAdvance ?? time
        motions[key.rawValue].isPressed = true
    }

    func release(_ key: Key, at time: TimeInterval) {
        lastAdvance = lastAdvance ?? time
        motions[key.rawValue].isPressed = false
    }

    /// Moves everything to `time`, and says whether it looks any different.
    func advance(to time: TimeInterval) -> Bool {
        let (motionsBefore, playerBefore) = (motions, player)
        let elapsed = Float(min(time - (lastAdvance ?? time), 1.0 / 20))
        for index in motions.indices { motions[index].advance(by: elapsed) }
        if time >= lastRefresh + Self.refreshInterval {
            player.advance(by: Float(min(time - lastRefresh, 1.0 / 20)))
            lastRefresh = time
        }
        lastAdvance = isMoving ? time : nil
        return motions != motionsBefore || player != playerBefore
    }
}
