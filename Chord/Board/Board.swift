import Foundation

/// The circuit board inside the case, in millimetres from its middle. It is designed to work, but was never made.
nonisolated struct Board: Decodable {
    enum Layer: String, Decodable { case top, in1, in2, bottom, both }

    /// The outline is a sum of rounded rectangles, less the holes cut into it.
    struct Outline: Decodable {
        let add: Bool
        let center: SIMD2<Float>
        let size: SIMD2<Float>
        let corner: Float
        /// Of the superellipse that the corner is cut to. The board follows the curve of the case, and holes are round.
        let exponent: Float
    }

    struct Part: Decodable {
        enum Kind: String, Decodable {
            case qfn, sot23, chip, capacitor, inductor, led, crystal, antenna, shield, connector, usb, card, jack, battery, dome,
                 screw, testpad
        }

        let name: String
        let kind: Kind
        let value: String
        /// What is printed on top of it, a line at a time: the package marking of a chip, the label of a battery.
        let marking: String
        let center: SIMD2<Float>
        let size: SIMD2<Float>
        /// In degrees, counterclockwise.
        let turn: Float
        let height: Float
    }

    struct Pad: Decodable {
        let part: String
        let layer: Layer
        let center: SIMD2<Float>
        let size: SIMD2<Float>
        let corner: Float
        let turn: Float
        let hole: Float
    }

    struct Track: Decodable {
        let layer: Layer
        let width: Float
        let points: [SIMD2<Float>]
    }

    struct Via: Decodable {
        let center: SIMD2<Float>
        let diameter: Float
        let hole: Float
    }

    enum Print: Decodable {
        case text(String, center: SIMD2<Float>, height: Float, turn: Float)
        case line([SIMD2<Float>], width: Float)

        private enum CodingKeys: CodingKey { case text, center, height, turn, line, width }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            if let points = try container.decodeIfPresent([SIMD2<Float>].self, forKey: .line) {
                self = .line(points, width: try container.decode(Float.self, forKey: .width))
            } else {
                self = .text(
                    try container.decode(String.self, forKey: .text),
                    center: try container.decode(SIMD2<Float>.self, forKey: .center),
                    height: try container.decode(Float.self, forKey: .height),
                    turn: try container.decode(Float.self, forKey: .turn)
                )
            }
        }
    }

    struct Wire: Decodable {
        enum Color: String, Decodable { case red, black }

        let color: Color
        let width: Float
        let points: [SIMD2<Float>]
    }

    let outline: [Outline]
    let parts: [Part]
    let pads: [Pad]
    let tracks: [Track]
    let vias: [Via]
    let silkscreen: [Print]
    let wires: [Wire]

    static let deck = try! JSONDecoder().decode(
        Board.self, from: Data(contentsOf: Bundle.main.url(forResource: "Board", withExtension: "json")!)
    )
}
