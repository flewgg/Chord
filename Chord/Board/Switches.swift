import simd

/// The frame and the plate under a key, hinged like scissors so that it comes down level. In millimetres from the middle
/// of the plate's hole, measured from the drawings in Apple's repair manual.
nonisolated private struct Scissor {
    /// Half the width of the frame: at the top, where it bulges, and at the bottom.
    let shoulder: Float
    let bulge: Float
    let foot: Float
    let bulgeHeight: ClosedRange<Float>
    let height: ClosedRange<Float>
    /// The frame turns on pins in the keycap at the top, and on rods in steel hooks at the bottom.
    let pin: Float
    let rod: Float
    let rodHeight: Float
    /// The plate and the opening around it.
    let opening: ClosedRange<Float>
    let plate: Float
    let plateHeight: ClosedRange<Float>
    let slot: Float
    let window: Float
    let windowSize: SIMD2<Float>
    let hole: Float

    /// A1, under control, and here under the other two.
    static let narrow = Scissor(
        shoulder: 6.0, bulge: 6.8, foot: 5.7, bulgeHeight: -2.8...2.4, height: -6.36...6.42, pin: 6.65, rod: 6.8, rodHeight: -5.88,
        opening: -5.53...5.55, plate: 4.19, plateHeight: -4.55...5.38, slot: 3.42, window: 3.27,
        windowSize: [1.1, 1.4], hole: 6.6
    )
    /// G1, under command, and here under play.
    static let wide = Scissor(
        shoulder: 8.3, bulge: 9.06, foot: 8.0, bulgeHeight: -2.6...2.05, height: -6.28...6.54, pin: 8.9, rod: 9.28, rodHeight: -5.8,
        opening: -5.45...5.43, plate: 5.3, plateHeight: -4.47...5.22, slot: 4.25, window: 4.02,
        windowSize: [1.1, 1.4], hole: 6.5
    )
}

nonisolated extension BoardDrawing {
    /// What stands between the keys and the board, as in a MacBook Air.
    mutating func drawSwitches() {
        for key in [Key.previous, .play, .next] { draw(key == .play ? .wide : .narrow, at: DeckGeometry.center(of: key)) }
    }

    /// Clear silicone over a pair of contacts. It folds under the key, and pushes it back up.
    mutating func drawDome(at center: SIMD2<Float>, diameter: Float) {
        if areKeysDown {
            // The wall buckles outward, and the top drops into the middle.
            disc(center, diameter: diameter * 1.12, color: .siliconeEdge, lean: 0.5, on: .parts)
            disc(center, diameter: diameter * 1.12 - 0.3, color: .silicone, on: .parts)
            disc(center, diameter: diameter * 0.86, color: .siliconeFold, blur: 0.14, lean: -0.6, on: .parts)
            disc(center, diameter: diameter * 0.60, color: .siliconeEdge, blur: 0.12, lean: -0.8, on: .parts)
            disc(center, diameter: diameter * 0.46, color: .silicone, blur: 0.05, on: .parts)
            return
        }
        disc(center, diameter: diameter, color: .siliconeEdge, lean: 0.5, on: .parts)
        disc(center, diameter: diameter - 0.3, color: .silicone, on: .parts)
        disc(center, diameter: diameter * 0.74, color: .siliconeEdge, blur: 0.1, lean: -0.5, on: .parts)
        disc(center, diameter: diameter * 0.68, color: .silicone, blur: 0.12, on: .parts)
        disc(center, diameter: diameter * 0.44, color: .siliconeEdge, blur: 0.08, lean: 0.6, on: .parts)
        disc(center, diameter: diameter * 0.38, color: .silicone, blur: 0.06, on: .parts)
        disc(center - Self.away * diameter * 0.3, diameter: diameter * 0.16, color: .shine, blur: 0.18, on: .parts)
    }

    private mutating func draw(_ scissor: Scissor, at center: SIMD2<Float>) {
        func at(_ x: Float, _ y: Float) -> SIMD2<Float> { center + SIMD2(x, y) }
        // The frame rises toward the top, where it holds the key, and the plate toward the bottom. When they come down, they
        // reach further, get the same light, and lie on their own shadow.
        let reach: Float = areKeysDown ? 0.5 : 0
        let frame: SIMD4<Float> = .nylon * (areKeysDown ? SIMD4(repeating: 1) : SIMD4(0.80, 0.80, 0.80, 1))
        let top = scissor.height.upperBound + reach, bottom = scissor.height.lowerBound
        let middle = (top + bottom) / 2

        box(at(0, middle) + Self.away * (areKeysDown ? 0.2 : 0.7), SIMD2(scissor.bulge * 2, top - bottom), corner: 1.2,
            color: .shadow, blur: areKeysDown ? 0.1 : 0.4, on: .board)

        // Steel hooks, soldered to the board: a pair at the top for the plate, and one for each rod.
        for side: Float in [-1, 1] {
            steel(at(side * 2.9, top + 0.1), SIMD2(0.75, 0.9))
            steel(at(side * (scissor.rod - 0.35), scissor.rodHeight + 0.2), SIMD2(1.0, 1.7))
        }
        steel(at(0, top - 0.05), SIMD2(5.2, 0.5))

        // The frame, on its pins and rods.
        let bulge = scissor.bulgeHeight
        for (color, inset, lean): (SIMD4<Float>, Float, Float) in [(.nylonEdge, 0, 0.8), (frame, 0.2, 0)] {
            box(at(0, 4.5 + reach), SIMD2(scissor.pin * 2, 0.85) - inset, corner: 0.2, color: color, lean: lean, on: .parts)
            box(at(0, scissor.rodHeight), SIMD2(scissor.rod * 2, 0.83) - inset, corner: 0.2, color: color, lean: lean, on: .parts)
            box(at(0, (top + bulge.lowerBound) / 2), SIMD2(scissor.shoulder * 2, top - bulge.lowerBound) - inset, corner: 0.75,
                color: color, lean: lean, on: .parts)
            box(at(0, (bulge.upperBound + bottom) / 2), SIMD2(scissor.foot * 2, bulge.upperBound - bottom) - inset, corner: 0.6,
                color: color, lean: lean, on: .parts)
            box(at(0, (bulge.lowerBound + bulge.upperBound) / 2),
                SIMD2(scissor.bulge * 2, bulge.upperBound - bulge.lowerBound) - inset, corner: 0.95, color: color, lean: lean,
                on: .parts)
        }

        // The plate in its opening, on two pivots.
        let opening = scissor.opening
        let plate = scissor.plateHeight.lowerBound - reach...scissor.plateHeight.upperBound
        let openingSize = SIMD2(scissor.plate * 2 + 0.44, opening.upperBound - opening.lowerBound)
        box(at(0, (opening.lowerBound + opening.upperBound) / 2), openingSize + 0.2, corner: 0.6, color: .nylonEdge, lean: -0.8, on: .parts)
        box(at(0, (opening.lowerBound + opening.upperBound) / 2), openingSize, corner: 0.5, color: .hollow, on: .parts)
        box(center, SIMD2(scissor.plate * 2 + 0.6, 1.7), corner: 0.1, color: .nylonEdge, on: .parts)
        let plateCenter = at(0, (plate.lowerBound + plate.upperBound) / 2)
        let plateSize = SIMD2(scissor.plate * 2, plate.upperBound - plate.lowerBound)
        box(plateCenter, plateSize, corner: 0.45, color: .nylonEdge, lean: 0.8, on: .parts)
        box(plateCenter, plateSize - 0.2, corner: 0.35, color: .nylon, on: .parts)
        box(at(0, plate.lowerBound + 0.55), SIMD2(scissor.plate * 2 - 0.3, 0.09), corner: 0.04, color: .nylonEdge, on: .parts)
        for side: Float in [-1, 1] {
            cut(at(side * scissor.slot, plate.upperBound - 1.45), SIMD2(0.56, 2.75))
            cut(at(side * scissor.window, plate.lowerBound + 0.55 + scissor.windowSize.y / 2), scissor.windowSize)
        }
        cut(center, SIMD2(repeating: scissor.hole), corner: scissor.hole / 2)

        if opening.lowerBound - bottom < 0.2 {
            // The frame is open at the bottom, where the plate is hooked in instead.
            steel(at(0, bottom + 0.6), SIMD2(3.5, 1.2))
        } else {
            // It reaches in between the clips of the keycap.
            box(at(0, opening.lowerBound + 0.35), SIMD2(4.4, 0.85), corner: 0.3, color: .nylonEdge, lean: 0.8, on: .parts)
            box(at(0, opening.lowerBound + 0.2), SIMD2(4.2, 0.95), corner: 0.25, color: .nylon, on: .parts)
        }
    }

    private mutating func steel(_ center: SIMD2<Float>, _ size: SIMD2<Float>) {
        box(center, size, corner: 0.1, color: .seam, lean: 0.8, on: .parts)
        box(center, size - 0.16, corner: 0.06, color: .steel, on: .parts)
    }

    /// A hole through to the board.
    private mutating func cut(_ center: SIMD2<Float>, _ size: SIMD2<Float>, corner: Float = 0.25) {
        box(center, size + 0.16, corner: corner + 0.08, color: .nylonEdge, lean: -0.8, on: .parts)
        box(center, size, corner: corner, color: .hollow, on: .parts)
    }
}
