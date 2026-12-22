import AppKit
import simd

/// The symbols on the keys: the SF Symbols that Apple prints on the media keys of the Mac. AppKit only hands them out as
/// pictures, so each is drawn large and its edge traced, as line segments in millimetres from the key's lower left corner.
enum LegendOutline {
    static let symbols: [(key: Key, name: String)] = [
        (.previous, "backward.fill"), (.play, "playpause.fill"), (.next, "forward.fill"),
    ]

    private static let pointSize: CGFloat = 200
    private static let pixelsPerMillimeter: Float = 32

    static func segments(of symbol: String, on key: Key) -> [SIMD4<Float>] {
        let edge = trace(picture(of: symbol))
        let corners = edge.flatMap { [$0.lowHalf, $0.highHalf] }
        let middle = (corners.reduce(corners[0], simd_min) + corners.reduce(corners[0], simd_max)) / 2
        let center = DeckGeometry.size(of: key) / 2
        return edge.map {
            SIMD4(
                lowHalf: ($0.lowHalf - middle) / pixelsPerMillimeter + center,
                highHalf: ($0.highHalf - middle) / pixelsPerMillimeter + center
            )
        }
    }

    private static func picture(of symbol: String) -> CGContext {
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)!
            .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: pointSize, weight: .regular))!
        let context = CGContext(
            data: nil, width: Int(image.size.width), height: Int(image.size.height), bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue
        )!
        context.draw(image.cgImage(forProposedRect: nil, context: nil, hints: nil)!, in: CGRect(origin: .zero, size: image.size))
        return context
    }

    /// Marching squares. The edge passes where the picture is half covered, with the inside on its left.
    private static func trace(_ picture: CGContext) -> [SIMD4<Float>] {
        let pixels = picture.data!.assumingMemoryBound(to: UInt8.self)
        func coverage(_ point: SIMD2<Int>) -> Float {
            Float(pixels[(picture.height - 1 - point.y) * picture.bytesPerRow + point.x]) / 255 - 0.5
        }

        var edge: [SIMD4<Float>] = []
        for y in 0..<picture.height - 1 {
            for x in 0..<picture.width - 1 {
                let corners = [SIMD2(x, y), SIMD2(x + 1, y), SIMD2(x + 1, y + 1), SIMD2(x, y + 1)]
                var leaving: [SIMD2<Float>] = []
                var entering: [SIMD2<Float>] = []
                for (index, corner) in corners.enumerated() {
                    let next = corners[(index + 1) % 4]
                    let (here, there) = (coverage(corner), coverage(next))
                    guard (here > 0) != (there > 0) else { continue }
                    let crossing = simd_mix(SIMD2<Float>(corner), SIMD2<Float>(next), SIMD2(repeating: here / (here - there)))
                    if here > 0 { leaving.append(crossing) } else { entering.append(crossing) }
                }
                for (start, end) in zip(leaving, entering) { edge.append(SIMD4(lowHalf: start, highHalf: end)) }
            }
        }
        return edge
    }
}
