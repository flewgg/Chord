import simd

/// Three keys under a display as wide as all of them, in millimetres. The outer keys are as large as control on a MacBook
/// Air, and the middle one is as large as command.
nonisolated enum DeckGeometry {
    static let keyHeight: Float = 16.017
    static let keySpacing: Float = 2.5
    static let keyWidth: Float = 16.475
    static let playWidth: Float = 21.217

    static let blockSize = SIMD2<Float>(BlockWidth, BlockHeight)
    /// Leaves room around the block for its shadow.
    static let windowSize = blockSize + 40

    static func size(of key: Key) -> SIMD2<Float> {
        switch key {
        case .previous, .next: SIMD2(keyWidth, keyHeight)
        case .play: SIMD2(playWidth, keyHeight)
        case .display: SIMD2(2 * (keyWidth + keySpacing) + playWidth, keyHeight)
        }
    }

    static func center(of key: Key) -> SIMD2<Float> {
        let column = (keyWidth + playWidth) / 2 + keySpacing
        let row = (keyHeight + keySpacing) / 2
        return switch key {
        case .previous: SIMD2(-column, -row)
        case .play: SIMD2(0, -row)
        case .next: SIMD2(column, -row)
        case .display: SIMD2(0, row)
        }
    }

    static func key(at point: SIMD2<Float>) -> Key? {
        Key.allCases.first { all(abs(point - center(of: $0)) .< size(of: $0) / 2) }
    }

    /// How far a key sits off the middle of its hole. It hangs from two hinges with a little play, so the gap around
    /// it is never the same on all sides.
    static func offset(of key: Key) -> SIMD2<Float> {
        switch key {
        case .previous: SIMD2(0.05, 0.01)
        case .play: SIMD2(-0.04, -0.03)
        case .next: SIMD2(0.02, 0.05)
        case .display: .zero
        }
    }

    /// Nor does it sit quite level, which gives neighbours a slightly different shade.
    static func tilt(of key: Key) -> SIMD2<Float> {
        switch key {
        case .previous: SIMD2(-0.012, 0.006)
        case .play: SIMD2(0.010, 0.012)
        case .next: SIMD2(-0.004, -0.012)
        case .display: .zero
        }
    }
}
