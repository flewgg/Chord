import Foundation
import simd

/// Plays records. There is one in every colour, and the plastic of the keys is that of the record that is on.
nonisolated struct Player: Equatable {
    /// How long a record plays, in seconds. Then it starts over.
    static let length: Float = 180
    /// Records turn 33⅓ times a minute.
    private static let turnsPerSecond: Float = 100.0 / 3 / 60
    /// How long it takes to get up to speed or come to a stop, and to change records.
    private static let runUp: Float = 0.22
    private static let changeover: Float = 0.08

    private(set) var record: Finish
    /// The one before it, which slides out of the display to one side while the new one comes in from the other.
    private(set) var lastRecord: Finish
    private(set) var isGoingForward = true
    /// How much of the change is still to come, from 1 to 0.
    private(set) var change: Float = 0

    var isPlaying = true
    /// 1 at full speed, and 0 once it stands still.
    private(set) var speed: Float = 1
    private(set) var position: Float = 0
    /// How far the record has turned, in turns.
    private(set) var turn: Float = 0

    init(record: Finish) {
        self.record = record
        lastRecord = record
    }

    var isMoving: Bool { isPlaying || speed > 0 || change > 0 }
    var dye: SIMD3<Float> { simd_mix(record.dye, lastRecord.dye, SIMD3(repeating: change)) }
    var lettering: SIMD3<Float> { simd_mix(record.lettering, lastRecord.lettering, SIMD3(repeating: change)) }
    /// The display dims when nothing plays.
    var brightness: Float { 0.5 + 0.5 * speed }

    /// The records stand in a circle, and it goes the shorter way around.
    mutating func put(on next: Finish) {
        guard next != record else { return }
        isGoingForward = record.steps(to: next) <= Finish.allCases.count / 2
        (lastRecord, record) = (record, next)
        change = 1
        position = 0
    }

    mutating func advance(by time: Float) {
        speed = Self.ease(speed, to: isPlaying ? 1 : 0, by: time / Self.runUp)
        change = Self.ease(change, to: 0, by: time / Self.changeover)
        position = (position + speed * time).truncatingRemainder(dividingBy: Self.length)
        turn = (turn + speed * time * Self.turnsPerSecond).truncatingRemainder(dividingBy: 1)
    }

    /// Goes the same share of what is left in every moment, until that is too little to see.
    private static func ease(_ value: Float, to target: Float, by time: Float) -> Float {
        let left = (value - target) * exp(-time)
        return abs(left) < 0.005 ? target : target + left
    }
}
