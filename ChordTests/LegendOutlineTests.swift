import simd
import Testing
@testable import Chord

@MainActor
struct LegendOutlineTests {
    private func ink(on key: Key) throws -> (low: SIMD2<Float>, high: SIMD2<Float>) {
        let symbol = try #require(LegendOutline.symbols.first { $0.key == key })
        let points = LegendOutline.segments(of: symbol.name, on: key).flatMap { [$0.lowHalf, $0.highHalf] }
        return (points.reduce(points[0], pointwiseMin), points.reduce(points[0], pointwiseMax))
    }

    @Test(arguments: [Key.previous, .play, .next]) func symbolsAreInTheMiddleOfTheirKey(key: Key) throws {
        let ink = try ink(on: key)
        #expect(simd_length(ink.low + ink.high - DeckGeometry.size(of: key)) < 0.01)
    }

    @Test func symbolsAreEquallyHigh() throws {
        let heights = try [Key.previous, .play, .next].map { key in
            let ink = try ink(on: key)
            return ink.high.y - ink.low.y
        }
        #expect(heights.allSatisfy { abs($0 - heights[0]) < 0.1 })
        #expect((4...5).contains(heights[0]))
    }

    /// Going around a shape on its left adds up to a positive area.
    @Test(arguments: ["backward.fill", "playpause.fill", "forward.fill"]) func theInsideIsOnTheLeft(symbol: String) {
        let area = LegendOutline.segments(of: symbol, on: .play).reduce(0) { $0 + simd_cross($1.lowHalf, $1.highHalf).z / 2 }
        #expect(area > 5)
    }
}
