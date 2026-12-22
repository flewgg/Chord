import Testing
@testable import Chord

struct PlayerTests {
    private var player = Player(record: .grape)

    private mutating func play(for seconds: Float) {
        for _ in 0..<Int(seconds * 30) { player.advance(by: 1.0 / 30) }
    }

    @Test mutating func aRecordPlaysAndStartsOver() {
        play(for: 60)
        #expect(abs(player.position - 60) < 0.1)
        play(for: Player.length)
        #expect(abs(player.position - 60) < 0.1)
    }

    @Test mutating func itRunsDownWhenItIsPaused() {
        play(for: 1)
        player.isPlaying = false
        player.advance(by: 1.0 / 30)
        #expect(player.speed > 0.5 && player.speed < 1)
        play(for: 3)
        #expect(player.speed == 0)
        #expect(!player.isMoving)
        #expect(player.brightness < 1)
    }

    @Test mutating func theColourChangesWithTheRecord() {
        play(for: 5)
        player.put(on: .lime)
        #expect(player.position == 0)
        #expect(player.dye == Finish.grape.dye)
        play(for: 1)
        #expect(player.dye == Finish.lime.dye)
        #expect(player.lettering == Finish.lime.lettering)
    }

    @Test mutating func puttingOnTheSameRecordChangesNothing() {
        play(for: 5)
        let before = player
        player.put(on: .grape)
        #expect(player == before)
    }

    @Test(arguments: Finish.allCases) mutating func theRecordsStandInACircle(finish: Finish) {
        #expect(finish.next.previous == finish)
        player = Player(record: finish)
        player.put(on: finish.next)
        #expect(player.isGoingForward)
        player.put(on: finish)
        #expect(!player.isGoingForward)
    }
}
