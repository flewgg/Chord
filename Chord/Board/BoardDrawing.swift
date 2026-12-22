import simd

/// The board and its parts as rounded boxes, in the order they are painted. Colours and finishes are measured from
/// photos of Apple's logic boards, sizes from the parts' datasheets.
nonisolated struct BoardDrawing {
    private(set) var shapes: [BoardShape] = []
    /// Everything is drawn twice: with all keys up, and with all of them down.
    let areKeysDown: Bool

    static let away = SIMD2<Float>(0.55, -0.83)

    init(of board: Board, areKeysDown: Bool) {
        self.areKeysDown = areKeysDown
        let kinds = Dictionary(uniqueKeysWithValues: board.parts.map { ($0.name, $0.kind) })
        drawBoard(board, kinds: kinds)
        for wire in board.wires { drawWire(wire) }
        for part in board.parts where part.kind != .dome { draw(part, pads: board.pads.filter { $0.part == part.name }) }
        drawSwitches()
        for part in board.parts where part.kind == .dome { draw(part, pads: []) }
    }

    // MARK: The bare board

    private mutating func drawBoard(_ board: Board, kinds: [String: Board.Part.Kind]) {
        // A matte mask right to the routed edge, where the glass weave shows.
        for piece in board.outline where piece.add {
            box(piece.center, piece.size, corner: piece.corner, exponent: piece.exponent, color: .weave, lean: 0.6, on: .board)
            box(piece.center, piece.size - 0.2, corner: piece.corner - 0.1, exponent: piece.exponent, color: .mask, on: .board)
        }
        // Copper under the mask shows only as the edges of what it raises.
        for track in board.tracks where track.layer == .top {
            line(track.points, width: track.width + 0.06, color: .maskEdge, lean: 0.6, on: .board)
            line(track.points, width: track.width - 0.06, color: .maskOnCopper, on: .board)
        }
        // Vias are plugged and tented: a dimple in the mask.
        for via in board.vias {
            disc(via.center, diameter: via.diameter, color: .maskEdge, lean: -0.8, on: .board)
            disc(via.center, diameter: via.hole, color: .maskOnCopper, on: .board)
        }
        for pad in board.pads where pad.layer != .bottom {
            // The mask stays clear of the pads by a hair. Test points and the rings under screws are bare gold; the rest
            // is under solder, domed by the paste.
            let isGold = pad.hole > 0 || kinds[pad.part] == .testpad
            box(pad.center, pad.size + 0.1, corner: pad.corner + 0.05, turn: pad.turn, color: .bareBoard, on: .board)
            box(pad.center, pad.size, corner: pad.corner, turn: pad.turn, color: isGold ? .gold : .tin, lean: 0.5, on: .board)
        }
        for piece in board.outline where !piece.add {
            box(piece.center, piece.size + 0.2, corner: piece.corner + 0.1, color: .weave, lean: -0.6, on: .board)
            box(piece.center, piece.size, corner: piece.corner, color: .hollow, on: .board)
        }
        for pad in board.pads where pad.hole > 0 { disc(pad.center, diameter: pad.hole, color: .hollow, on: .board) }
        for print in board.silkscreen {
            switch print {
            case .text(let string, let center, let height, let turn):
                text(string, center, height: height, turn: turn, color: .ink, on: .board)
            case .line(let points, let width):
                line(points, width: width, color: .ink, on: .board)
            }
        }
    }

    private mutating func drawWire(_ wire: Board.Wire) {
        let color: SIMD4<Float> = wire.color == .red ? .redWire : .blackWire
        line(wire.points.map { $0 + Self.away * 0.5 }, width: wire.width, color: .shadow, blur: 0.25, on: .board)
        line(wire.points, width: wire.width, color: color, on: .parts)
        line(wire.points.map { $0 - Self.away * wire.width * 0.2 }, width: wire.width * 0.22, color: .shine, on: .parts)
    }

    // MARK: The parts

    private mutating func draw(_ part: Board.Part, pads: [Board.Pad]) {
        let size = part.size
        let least = min(size.x, size.y)
        func at(_ x: Float, _ y: Float) -> SIMD2<Float> { part.center + SIMD2(x, y).turned(by: part.turn) }
        /// Lines of laser marking, read along the longer side.
        func mark(height: Float, color: SIMD4<Float> = .laser) {
            let lines = part.marking.split(separator: "\n")
            let turn = part.turn + (size.y > size.x ? 90 : 0)
            for (index, line) in lines.enumerated() {
                let row = (Float(lines.count - 1) / 2 - Float(index)) * height * 1.6
                text(String(line), part.center + SIMD2(0, row).turned(by: turn), height: height, turn: turn, color: color, on: .parts)
            }
        }

        switch part.kind {
        case .screw, .testpad, .card, .jack: break
        case .dome:
            disc(part.center + Self.away * 0.5, diameter: least, color: .shadow, blur: 0.35, on: .board)
        default:
            box(part.center + Self.away * part.height * 0.45, size, corner: 0.1, turn: part.turn, color: .shadow,
                blur: 0.1 + part.height * 0.12, on: .board)
        }

        switch part.kind {
        case .qfn:
            // Moulded epoxy, sawn square; the terminals end flush with the sides, so only their solder shows. Pin 1 is
            // a laser dot in the corner.
            box(part.center, size, corner: 0.06, turn: part.turn, color: .epoxyEdge, lean: 0.7, on: .parts)
            box(part.center, size - 0.1, corner: 0.04, turn: part.turn, color: .epoxy, on: .parts)
            disc(at(-size.x / 2 + least * 0.12, size.y / 2 - least * 0.12), diameter: least * 0.08, color: .laser, on: .parts)
            mark(height: least * 0.11)
        case .sot23:
            // Gull-wing legs reach from the body to the middle of their pads.
            for pad in pads {
                let offset = (pad.center - part.center).turned(by: -part.turn)
                let isAbove = abs(offset.y) - size.y / 2 > abs(offset.x) - size.x / 2
                let width = min(pad.size.x, pad.size.y) * 0.65
                let foot = isAbove ? SIMD2(offset.x, offset.y.signed(size.y / 2)) : SIMD2(offset.x.signed(size.x / 2), offset.y)
                line([at(foot.x, foot.y), pad.center], width: width, color: .leg, lean: 0.6, on: .parts)
            }
            box(part.center, size, corner: 0.08, turn: part.turn, color: .epoxyEdge, lean: 0.7, on: .parts)
            box(part.center, size - 0.16, corner: 0.05, turn: part.turn, color: .epoxy, on: .parts)
            mark(height: min(least * 0.28, 0.5))
        case .chip, .capacitor, .inductor, .led, .antenna:
            // Tinned end caps on a body that sits between them.
            let end = size.x * (part.kind == .antenna ? 0.12 : part.kind == .led ? 0.16 : 0.22)
            box(part.center, size, corner: 0.05, turn: part.turn, color: .tin, lean: 0.6, on: .parts)
            let body: SIMD4<Float> = switch part.kind {
            case .chip: .resistor
            case .capacitor: .ceramic
            case .led: .white
            default: .whiteCeramic
            }
            box(part.center, SIMD2(size.x - end * 2, size.y), corner: 0.03, turn: part.turn, color: body, on: .parts)
            switch part.kind {
            case .led:
                // Yellow phosphor fills the cup of the white housing; one corner is cut away at the cathode.
                box(part.center, SIMD2(size.x - end * 2, size.y) - 0.16, corner: 0.08, turn: part.turn, color: .phosphor, on: .parts)
                box(at(-size.x / 2 + end + 0.06, size.y / 2 - 0.06), SIMD2(0.12, 0.12), corner: 0.02, turn: part.turn + 45,
                    color: .cathode, on: .parts)
            case .antenna:
                // The feed end is marked with a dot.
                disc(at(-size.x / 2 + end + 0.3, 0), diameter: 0.25, color: .epoxy, on: .parts)
            default: break
            }
            mark(height: min(size.y * 0.32, 0.4), color: .ink)
        case .crystal:
            // A seam-welded lid on a ceramic base that shows round it.
            box(part.center, size, corner: 0.1, turn: part.turn, color: .ceramicBase, lean: 0.6, on: .parts)
            box(part.center, size - 0.24, corner: 0.12, turn: part.turn, color: .nickel, lean: 0.5, on: .parts)
            box(part.center - Self.away * 0.04, size - 0.4, corner: 0.06, turn: part.turn, color: .nickel * 1.06, blur: 0.08,
                on: .parts)
            mark(height: least * 0.16, color: .etched)
        case .shield:
            // Nickel silver, drawn into a lid, with rows of holes for the solder to reflow under it and a plain square in
            // the middle where the machine picks it up.
            box(part.center, size, corner: 0.35, turn: part.turn, color: .seam, lean: 0.8, on: .parts)
            box(part.center - Self.away * 0.05, size - 0.2, corner: 0.28, turn: part.turn, color: .nickel, on: .parts)
            box(part.center - Self.away * 0.3, size - 1.4, corner: 0.2, turn: part.turn, color: .shine * 0.25, blur: 0.5,
                on: .parts)
            let pitch: Float = 1.5
            let count = SIMD2<Int>((size - 1.2) / pitch)
            for row in 0...count.y {
                for column in 0...count.x {
                    let spot = (SIMD2(Float(column), Float(row)) - SIMD2<Float>(count) / 2) * pitch
                    guard abs(spot.x) > 2.4 || abs(spot.y) > 2.4 else { continue }
                    disc(at(spot.x, spot.y), diameter: 0.5, color: .hollow, lean: -0.6, on: .parts)
                }
            }
        case .connector:
            // The ribbon of the display slides into a nylon housing, and a black bar folds down behind it to hold it.
            box(at(size.x / 2 + 1.4, 0), SIMD2(5, size.y - 1.4), corner: 0.1, turn: part.turn, color: .polyimide, lean: 0.4, on: .parts)
            for trace in stride(from: 1.2 - size.y / 2, through: size.y / 2 - 1.2, by: 0.6) {
                box(at(size.x / 2 + 1.4, trace), SIMD2(5, 0.26), corner: 0.05, turn: part.turn, color: .flexCopper, on: .parts)
            }
            box(part.center, SIMD2(size.x - 0.8, size.y), corner: 0.15, turn: part.turn, color: .nylonHousing * 0.75, lean: 0.7, on: .parts)
            box(part.center, SIMD2(size.x - 1, size.y - 0.2), corner: 0.1, turn: part.turn, color: .nylonHousing, on: .parts)
            box(at(-size.x * 0.17, 0), SIMD2(size.x * 0.3, size.y - 0.5), corner: 0.1, turn: part.turn, color: .epoxy, lean: 0.9, on: .parts)
        case .usb:
            usbReceptacle(part, at: at)
        case .card:
            cardSocket(part)
        case .jack:
            headphoneJack(part, pads: pads)
        case .battery:
            pouch(part)
        case .screw:
            screw(part)
        case .dome:
            drawDome(at: part.center, diameter: least)
        case .testpad: break
        }
    }

    /// The receptacle of USB-C, seen from above: a deep-drawn steel shell, open at the edge of the board, with the
    /// insulator and the row of tinned contacts behind it.
    private mutating func usbReceptacle(_ part: Board.Part, at: (Float, Float) -> SIMD2<Float>) {
        let size = part.size
        // The open end faces out, away from the middle of the board.
        let out: Float = dot(at(0, 1) - part.center, part.center) > 0 ? 1 : -1
        let shell = SIMD2(size.x, size.y - 1.2)
        let middle = at(0, out * 0.6)
        box(at(0, -out * (size.y / 2 - 0.7)), SIMD2(size.x - 2.6, 1.4), corner: 0.1, turn: part.turn, color: .epoxy,
            on: .parts)
        box(middle, shell, corner: 0.5, turn: part.turn, color: .seam, lean: 0.8, on: .parts)
        box(middle - Self.away * 0.05, shell - 0.16, corner: 0.42, turn: part.turn, color: .steel304, on: .parts)
        box(middle - Self.away * 0.2, shell - 1.2, corner: 0.3, turn: part.turn, color: .shine * 0.3, blur: 0.4, on: .parts)
        // The two latch springs punched into the top, and the lip rolled round the opening.
        for side: Float in [-1, 1] {
            box(at(side * size.x * 0.27, out * 1.6), SIMD2(0.8, 2.2), corner: 0.12, turn: part.turn, color: .seam, lean: -0.6,
                on: .parts)
            box(at(side * size.x * 0.27, out * 1.7), SIMD2(0.55, 1.9), corner: 0.1, turn: part.turn, color: .steel304, on: .parts)
        }
        box(at(0, out * (size.y / 2 - 0.12)), SIMD2(size.x - 0.6, 0.24), corner: 0.1, turn: part.turn, color: .shine * 0.5,
            on: .parts)
    }

    /// A socket for a microSD card. It hangs under the board, so what shows through the window is its base: a gold spring in
    /// each of its eight slots, pressing on the card behind it. Past the edge of the board comes the end of the card.
    private mutating func cardSocket(_ part: Board.Part) {
        let window = SIMD2(part.center.x + 0.83, part.center.y + 0.185)
        let size = SIMD2<Float>(10.6, 7.1)
        box(window, size, corner: 0.5, color: .epoxyEdge, on: .board)
        for contact in 0..<8 {
            let x = window.x + Float(contact) * 1.1 - 3.21
            box(SIMD2(x, window.y + 1), SIMD2(0.8, 5.1), corner: 0.1, color: .hollow, lean: -0.6, on: .board)
            box(SIMD2(x, window.y + 2), SIMD2(0.7, 3), corner: 0.1, color: .gold * 0.55, on: .board)
            box(SIMD2(x, window.y + 0.85), SIMD2(0.4, 4.6), corner: 0.12, color: .gold, lean: 0.5, on: .board)
            box(SIMD2(x, window.y - 3.2), SIMD2(0.3, 0.3), corner: 0.05, color: .hollow, on: .board)
        }
        shadeWindow(window, size)
        let card = SIMD2<Float>(11, 2.15)
        box(SIMD2(window.x, part.center.y - 9.815 + card.y / 2), card, corner: 0.4, color: .epoxy, lean: 0.8, on: .board)
    }

    /// A 3.5 mm jack, under the board as well: a black housing with two pegs in the notch, and a barrel out to the front.
    /// Its leads come up through the board and are soldered on top.
    private mutating func headphoneJack(_ part: Board.Part, pads: [Board.Pad]) {
        let front = part.center.y - part.size.y / 2
        let notch = SIMD2(part.center.x, part.center.y - 1.1)
        let size = SIMD2<Float>(4.4, 9.8)
        box(notch, size, corner: 0.4, color: .epoxyEdge, on: .board)
        for y: Float in [1, -4] {
            disc(part.center + SIMD2(0, y) + Self.away * 0.3, diameter: 1.2, color: .shadow, blur: 0.2, on: .board)
            disc(part.center + SIMD2(0, y), diameter: 1.2, color: .epoxyEdge, lean: 0.9, on: .board)
            disc(part.center + SIMD2(0, y), diameter: 1, color: .epoxy, on: .board)
        }
        shadeWindow(notch, size)
        // Round, so it catches the light along its upper left.
        for (width, y, length): (Float, Float, Float) in [(4.4, -0.35, 0.7), (5.5, -1.85, 2.3)] {
            let middle = SIMD2(part.center.x, front + y)
            box(middle, SIMD2(width, length), corner: 0.05, color: .epoxy, on: .board)
            box(middle - SIMD2(1, 0), SIMD2(0.6, length), corner: 0.05, color: .shine * 0.12, blur: 0.5, on: .board)
        }
        for pad in pads {
            disc(pad.center, diameter: 1, color: .leg, blur: 0.12, lean: 0.8, on: .parts)
            disc(pad.center, diameter: 0.5, color: .tin, lean: 0.6, on: .parts)
        }
    }

    /// What lies under the board is in the shade of the edge that the lamp comes over.
    private mutating func shadeWindow(_ center: SIMD2<Float>, _ size: SIMD2<Float>) {
        box(center + SIMD2(0, size.y / 2 - 0.25), SIMD2(size.x, 0.5), corner: 0.1, color: .shadow, blur: 0.3, on: .board)
        box(center - SIMD2(size.x / 2 - 0.15, 0), SIMD2(0.3, size.y), corner: 0.1, color: .shadow, blur: 0.2, on: .board)
    }

    /// A lithium polymer pouch: aluminium laminate with its side seals folded up, and the cell's protection board taped
    /// over at the end where the tabs come out.
    private mutating func pouch(_ part: Board.Part) {
        let size = part.size
        let long = max(size.x, size.y)
        let along: Float = size.x >= size.y ? 0 : 90
        func on(_ x: Float, _ y: Float) -> SIMD2<Float> { part.center + SIMD2(x, y).turned(by: part.turn + along) }
        let width = min(size.x, size.y)
        box(part.center, SIMD2(long, width), corner: 0.6, turn: part.turn + along, color: .laminate * 0.7, lean: 0.8, on: .parts)
        box(on(-0.1, 0), SIMD2(long - 0.4, width - 1.3), corner: 0.5, turn: part.turn + along, color: .laminate, on: .parts)
        box(on(-0.1, 0), SIMD2(long - 2, width - 3), corner: 1, turn: part.turn + along, color: .shine * 0.12, blur: 1.2,
            on: .parts)
        // Polyimide tape: amber, and thin enough to show the board under it.
        box(on(long / 2 - 2.2, 0), SIMD2(4, width + 0.2), corner: 0.3, turn: part.turn + along, color: .kapton,
            on: .parts)
        let lines = part.marking.split(separator: "\n")
        for (index, line) in lines.enumerated() {
            let row = (Float(lines.count - 1) / 2 - Float(index)) * 1.4
            text(String(line), on(-2, row), height: 0.8, turn: part.turn + along, color: .print, on: .parts)
        }
    }

    /// Apple's screw: a low pan head with a Torx Plus recess, sized for the thread in its name, sitting on a gold ring.
    private mutating func screw(_ part: Board.Part) {
        let head = part.size.x * 0.88
        // Torx Plus 5IP: 1.42 mm across the lobes.
        let recess: Float = 1.42
        disc(part.center + Self.away * 0.3, diameter: head + 0.2, color: .shadow, blur: 0.25, on: .board)
        disc(part.center, diameter: head, color: .seam, lean: 0.8, on: .parts)
        disc(part.center - Self.away * 0.04, diameter: head - 0.18, color: .steel304, lean: 0.35, on: .parts)
        disc(part.center - Self.away * 0.25, diameter: head * 0.55, color: .shine * 0.6, blur: 0.35, on: .parts)
        for (scale, color, lean): (Float, SIMD4<Float>, Float) in [(1, .seam, -0.8), (0.8, .hollow, 0)] {
            for turn: Float in [0, 60, 120] {
                box(part.center, SIMD2(recess, recess * 0.42) * scale, corner: recess * 0.16 * scale, turn: part.turn + turn,
                    color: color, lean: lean, on: .parts)
            }
            disc(part.center, diameter: recess * 0.72 * scale, color: color, on: .parts)
        }
    }

    // MARK: Shapes

    enum Layer: UInt32 { case board, parts }

    mutating func box(
        _ center: SIMD2<Float>, _ size: SIMD2<Float>, corner: Float, exponent: Float = 2, turn: Float = 0, color: SIMD4<Float>,
        blur: Float = 0.035, lean: Float = 0, on layer: Layer
    ) {
        let heading = SIMD2<Float>(1, 0).turned(by: turn)
        shapes.append(BoardShape(
            center: center, halfSize: size / 2, heading: heading, corner: corner, exponent: exponent, blur: blur,
            slice: layer.rawValue + (areKeysDown ? UInt32(BoardSliceKeysDown) : 0), lean: lean,
            color: color
        ))
    }

    mutating func disc(_ center: SIMD2<Float>, diameter: Float, color: SIMD4<Float>, blur: Float = 0.035, lean: Float = 0, on layer: Layer) {
        box(center, SIMD2(repeating: diameter), corner: diameter / 2, color: color, blur: blur, lean: lean, on: layer)
    }

    mutating func line(
        _ points: [SIMD2<Float>], width: Float, color: SIMD4<Float>, blur: Float = 0.035, lean: Float = 0, on layer: Layer
    ) {
        for (start, end) in zip(points, points.dropFirst()) {
            let along = end - start
            box((start + end) / 2, SIMD2(length(along) + width, width), corner: width / 2,
                turn: atan2(along.y, along.x) * 180 / .pi, color: color, blur: blur, lean: lean, on: layer)
        }
    }

    private mutating func text(
        _ text: String, _ center: SIMD2<Float>, height: Float, turn: Float, color: SIMD4<Float>, on layer: Layer
    ) {
        let scale = height / StrokeFont.height
        for stroke in StrokeFont.strokes(of: text) {
            line(stroke.map { center + ($0 * scale).turned(by: turn) }, width: height * 0.15, color: color, on: layer)
        }
    }
}

/// What everything reflects, in linear light, measured where it could be against the white of iFixit's photos.
nonisolated extension SIMD4<Float> {
    static let mask = SIMD4<Float>(0.780, 0.785, 0.775, 1)
    static let maskOnCopper = SIMD4<Float>(0.660, 0.655, 0.630, 1)
    static let maskEdge = SIMD4<Float>(0.480, 0.480, 0.470, 1)
    static let weave = SIMD4<Float>(0.420, 0.400, 0.300, 1)
    static let bareBoard = SIMD4<Float>(0.300, 0.280, 0.200, 1)
    static let hollow = SIMD4<Float>(0.012, 0.012, 0.012, 1)
    static let gold = SIMD4<Float>(0.510, 0.380, 0.160, 1)
    static let tin = SIMD4<Float>(0.420, 0.430, 0.420, 1)
    static let ink = SIMD4<Float>(0.040, 0.040, 0.042, 1)
    static let shadow = SIMD4<Float>(0, 0, 0, 0.40)
    static let shine = SIMD4<Float>(1, 1, 1, 0.42)
    static let steel = SIMD4<Float>(0.640, 0.650, 0.660, 1)
    static let steel304 = SIMD4<Float>(0.340, 0.350, 0.320, 1)
    static let nickel = SIMD4<Float>(0.300, 0.305, 0.295, 1)
    static let seam = SIMD4<Float>(0.170, 0.175, 0.180, 1)
    static let leg = SIMD4<Float>(0.380, 0.385, 0.375, 1)
    static let nylon = SIMD4<Float>(0.720, 0.730, 0.740, 0.94)
    static let nylonEdge = SIMD4<Float>(0.330, 0.340, 0.350, 1)
    static let silicone = SIMD4<Float>(0.560, 0.575, 0.600, 1)
    static let siliconeFold = SIMD4<Float>(0.200, 0.205, 0.220, 1)
    static let siliconeEdge = SIMD4<Float>(0.360, 0.370, 0.390, 1)
    static let epoxy = SIMD4<Float>(0.030, 0.032, 0.036, 1)
    static let epoxyEdge = SIMD4<Float>(0.070, 0.074, 0.080, 1)
    static let laser = SIMD4<Float>(0.200, 0.205, 0.210, 1)
    static let etched = SIMD4<Float>(0.120, 0.122, 0.118, 1)
    static let resistor = SIMD4<Float>(0.022, 0.022, 0.024, 1)
    static let ceramic = SIMD4<Float>(0.130, 0.108, 0.093, 1)
    static let whiteCeramic = SIMD4<Float>(0.560, 0.540, 0.480, 1)
    static let ceramicBase = SIMD4<Float>(0.090, 0.075, 0.060, 1)
    static let white = SIMD4<Float>(0.780, 0.780, 0.750, 1)
    static let phosphor = SIMD4<Float>(0.780, 0.620, 0.120, 1)
    static let cathode = SIMD4<Float>(0.060, 0.240, 0.080, 1)
    static let laminate = SIMD4<Float>(0.300, 0.305, 0.310, 1)
    static let kapton = SIMD4<Float>(0.500, 0.230, 0.030, 0.8)
    static let nylonHousing = SIMD4<Float>(0.620, 0.600, 0.520, 1)
    static let polyimide = SIMD4<Float>(0.420, 0.200, 0.040, 1)
    static let flexCopper = SIMD4<Float>(0.520, 0.290, 0.090, 1)
    static let print = SIMD4<Float>(0.025, 0.025, 0.028, 1)
    static let redWire = SIMD4<Float>(0.700, 0.030, 0.020, 1)
    static let blackWire = SIMD4<Float>(0.025, 0.025, 0.027, 1)
}

private nonisolated extension SIMD2<Float> {
    func turned(by degrees: Float) -> Self {
        let angle = degrees * .pi / 180
        return SIMD2(x * cos(angle) - y * sin(angle), x * sin(angle) + y * cos(angle))
    }
}

private nonisolated extension Float {
    /// That much, on the same side of zero.
    func signed(_ magnitude: Float) -> Float { self < 0 ? -magnitude : magnitude }
}
