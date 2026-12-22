import Foundation

/// One key going down and coming back up.
nonisolated struct KeyMotion: Equatable {
    /// How far the keys of the MacBook Air move, in millimetres.
    static let fullTravel: Float = 1

    private static let pressStiffness: Float = 20000
    private static let releaseStiffness: Float = 3600
    private static let pressDamping: Float = 215
    private static let releaseDamping: Float = 84
    private static let step: Float = 1.0 / 960
    private static let restingSpeed: Float = 0.02
    private static let restingDistance: Float = 0.0005
    /// How far down the dome closes the contact, which turns on the light under the key.
    private static let contactTravel: Float = 0.3
    /// A tap is quick. The light takes a moment to fade, so that the eye can keep up.
    private static let afterglow: Float = 0.16
    private static let darkest: Float = 0.004

    private(set) var travel: Float = 0
    /// How bright the light under the key is, from 0 to 1.
    private(set) var glow: Float = 0
    private var velocity: Float = 0
    var isPressed = false

    private var target: Float { isPressed ? Self.fullTravel : 0 }

    var isMoving: Bool { isTraveling || glow != (isPressed ? 1 : 0) }

    private var isTraveling: Bool {
        abs(travel - target) > Self.restingDistance || abs(velocity) > Self.restingSpeed
    }

    mutating func advance(by time: Float) {
        guard isMoving else { return }
        var remaining = time
        while remaining > 0 {
            let step = min(remaining, Self.step)
            let stiffness = isPressed ? Self.pressStiffness : Self.releaseStiffness
            let damping = isPressed ? Self.pressDamping : Self.releaseDamping
            velocity += ((target - travel) * stiffness - velocity * damping) * step
            travel += velocity * step
            // The bottom of the travel is hard.
            if travel > Self.fullTravel {
                travel = Self.fullTravel
                velocity = 0
            }
            remaining -= step
        }
        if !isTraveling {
            travel = target
            velocity = 0
        }
        glow = travel > Self.contactTravel ? 1 : glow * exp(-time / Self.afterglow)
        if !isPressed && glow < Self.darkest && !isTraveling { glow = 0 }
    }
}
