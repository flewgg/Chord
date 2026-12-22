import simd

/// Which dots of the display are lit.
nonisolated struct Dots: Equatable {
    /// Where the title and the progress are.
    private static let middle = 26..<85
    /// The bars of the sound, and how high each gets.
    private static let bars: [(height: Float, pace: Float)] = [
        (0.35, 5.3), (0.65, 7.1), (1.0, 4.3), (0.75, 8.9), (0.95, 5.9), (0.6, 6.7), (0.3, 7.9),
    ]

    /// From the top left, in words of 32 dots. The lowest bit is the dot on the left.
    private(set) var words = [UInt32](repeating: 0, count: Int(DisplayRows * DisplayRowLength))

    init(showing player: Player) {
        drawRecord(turn: player.turn, center: SIMD2(12, 12))
        let shift = (player.isGoingForward ? 1 : -1) * Self.middle.count
        let slid = Int((Float(shift) * player.change).rounded())
        write(player.record.name.uppercased(), at: SIMD2(Self.middle.lowerBound + slid, 4))
        if player.change > 0 { write(player.lastRecord.name.uppercased(), at: SIMD2(Self.middle.lowerBound + slid - shift, 4)) }
        drawProgress(player.position / Player.length, row: 16)
        drawSound(at: player.position, level: player.speed, start: SIMD2(88, 12))
    }

    func isLit(_ column: Int, _ row: Int) -> Bool {
        words[row * Int(DisplayRowLength) + column / 32] >> (column % 32) & 1 == 1
    }

    private mutating func light(_ column: Int, _ row: Int) {
        words[row * Int(DisplayRowLength) + column / 32] |= 1 << (column % 32)
    }

    /// Light shines off its grooves on two sides. It would stay where it is, but then nobody could see the record turn.
    private mutating func drawRecord(turn: Float, center: SIMD2<Int>) {
        let along = SIMD2(cos(2 * .pi * turn), sin(2 * .pi * turn))
        for y in -9...9 {
            for x in -9...9 {
                let place = SIMD2<Float>(Float(x), Float(y))
                let distance = simd_length(place)
                let isHole = distance > 1 && distance < 3.2
                let shine = simd_dot(place, along) * simd_dot(place, SIMD2(-along.y, along.x))
                let isGroove = distance > 6 && distance < 7 && shine > 0
                if distance <= 9.4, !isHole, !isGroove { light(center.x + x, center.y + y) }
            }
        }
    }

    private mutating func write(_ text: String, at start: SIMD2<Int>) {
        for (index, character) in text.enumerated() where character != " " {
            for (row, line) in DotFont.letters[character]!.enumerated() {
                for (offset, dot) in line.enumerated() where dot == "#" {
                    let column = start.x + index * (DotFont.width + 1) + offset
                    if Self.middle.contains(column) { light(column, start.y + row) }
                }
            }
        }
    }

    /// A knob on a bar, which is dotted where it has not been yet.
    private mutating func drawProgress(_ progress: Float, row: Int) {
        let knob = Self.middle.lowerBound + Int((progress * Float(Self.middle.count - 4)).rounded())
        for column in Self.middle where column < knob || column % 2 == 0 { light(column, row + 1) }
        for column in Self.middle.lowerBound..<knob { light(column, row + 2) }
        for y in 0..<4 {
            for x in 0..<4 where (1...2).contains(x) || (1...2).contains(y) { light(knob + x, row + y) }
        }
    }

    /// Two beats a second, and between them every bar goes its own way.
    private mutating func drawSound(at time: Float, level: Float, start: SIMD2<Int>) {
        let beat = exp(-3 * (2 * time).truncatingRemainder(dividingBy: 1))
        for (index, bar) in Self.bars.enumerated() {
            let reach = Int((8 * level * bar.height * (0.25 + 0.45 * abs(sin(bar.pace * time)) + 0.3 * beat)).rounded())
            for y in -reach...reach {
                for x in 0..<2 { light(start.x + 3 * index + x, start.y + y) }
            }
        }
    }
}
