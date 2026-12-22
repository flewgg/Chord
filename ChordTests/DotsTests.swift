import Testing
@testable import Chord

struct DotsTests {
    private static let title = 26..<85

    private func litColumns(_ dots: Dots, rows: ClosedRange<Int>, columns: Range<Int> = 0..<Int(DisplayColumns)) -> [Int] {
        columns.filter { column in rows.contains { dots.isLit(column, $0) } }
    }

    private func player(_ record: Finish = .grape, after seconds: Float = 0) -> Player {
        var player = Player(record: record)
        for _ in 0..<Int(seconds * 30) { player.advance(by: 1.0 / 30) }
        return player
    }

    @Test(arguments: Finish.allCases) func everyTitleFits(finish: Finish) {
        #expect(finish.name.count * (DotFont.width + 1) - 1 <= Self.title.count)
        let columns = litColumns(Dots(showing: player(finish)), rows: 4...10, columns: 22..<88)
        #expect(columns.allSatisfy(Self.title.contains))
        #expect(columns.first! <= Self.title.lowerBound + 1)
    }

    /// Letters are drawn as they are read: the bar of an L is at the bottom, and its stem on the left.
    @Test func lettersAreTheRightWayRound() {
        let dots = Dots(showing: player(.lime))
        #expect((4...10).allSatisfy { dots.isLit(26, $0) })
        #expect((26...30).allSatisfy { dots.isLit($0, 10) })
        #expect(!dots.isLit(30, 4))
    }

    @Test func theKnobGoesFromOneEndToTheOther() {
        func knob(after seconds: Float) -> [Int] { litColumns(Dots(showing: player(after: seconds)), rows: 16...16, columns: 22..<88) }
        #expect(knob(after: 0) == [27, 28])
        #expect(knob(after: Player.length / 2).first! > 50)
        #expect(knob(after: Player.length - 1).last! == 83)
    }

    @Test func theSoundIsFlatWhenNothingPlays() {
        var player = player(after: 2)
        #expect(!litColumns(Dots(showing: player), rows: 0...10, columns: 88..<108).isEmpty)
        player.isPlaying = false
        for _ in 0..<90 { player.advance(by: 1.0 / 30) }
        let dots = Dots(showing: player)
        #expect(litColumns(dots, rows: 0...11, columns: 88..<108).isEmpty)
        #expect(litColumns(dots, rows: 12...12, columns: 88..<108).count == 14)
    }

    @Test func theRecordTurns() {
        let (first, second) = (Dots(showing: player()), Dots(showing: player(after: 0.4)))
        #expect((3...21).contains { row in (3...21).contains { first.isLit($0, row) != second.isLit($0, row) } })
    }

    @Test func noLetterIsMisshapen() {
        #expect(DotFont.letters.count == 26)
        for (name, rows) in DotFont.letters {
            #expect(rows.count == DotFont.height, "\(name)")
            #expect(rows.allSatisfy { $0.count == DotFont.width }, "\(name)")
        }
    }
}
