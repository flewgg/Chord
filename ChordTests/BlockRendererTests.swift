import CoreGraphics
import Foundation
import Metal
import Testing
@testable import Chord

@MainActor
final class BlockRendererTests {
    private static let pixelsPerMillimeter: Float = 8
    /// Between the keys and the lower edge of the block, where nothing is under the plastic.
    private static let bareCase = SIMD2(0, 6 - DeckGeometry.blockSize.y / 2)

    private let deck = Deck(record: .grape)
    private let renderer: BlockRenderer
    private let target: MTLTexture
    private var time = 0.0

    init() throws {
        renderer = BlockRenderer(view: MetalLayerView(frame: .zero), deck: deck)
        deck.player.isPlaying = false
        let size = DeckGeometry.windowSize * Self.pixelsPerMillimeter
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: FrameLoop.pixelFormat, width: Int(size.x), height: Int(size.y), mipmapped: false
        )
        descriptor.usage = .renderTarget
        descriptor.storageMode = .shared
        target = try #require(renderer.device.makeTexture(descriptor: descriptor))
        run(for: 2)
    }

    private func run(for seconds: Double) {
        let end = time + seconds
        while time < end {
            time += 1.0 / 60
            _ = deck.advance(to: time)
        }
    }

    private func render() throws -> [SIMD4<Float16>] {
        try render(with: renderer)
    }

    private func render(with renderer: BlockRenderer) throws -> [SIMD4<Float16>] {
        run(for: 1)
        let commandBuffer = try #require(renderer.commandQueue.makeCommandBuffer())
        renderer.encodeFrame(into: commandBuffer, target: target)
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        try #require(commandBuffer.error == nil)

        var pixels = [SIMD4<Float16>](repeating: .zero, count: target.width * target.height)
        target.getBytes(
            &pixels,
            bytesPerRow: target.width * MemoryLayout<SIMD4<Float16>>.stride,
            from: MTLRegionMake2D(0, 0, target.width, target.height),
            mipmapLevel: 0
        )
        return pixels
    }

    /// The average of a square of 2 mm around a point measured from the middle of the block.
    private func color(at point: SIMD2<Float>, in pixels: [SIMD4<Float16>]) -> SIMD4<Float> {
        let reach = Int(Self.pixelsPerMillimeter)
        let column = target.width / 2 + Int(point.x * Self.pixelsPerMillimeter)
        let row = target.height / 2 - Int(point.y * Self.pixelsPerMillimeter)
        var sum = SIMD4<Float>.zero
        for y in row - reach..<row + reach {
            for x in column - reach..<column + reach { sum += SIMD4<Float>(pixels[y * target.width + x]) }
        }
        return sum / Float(4 * reach * reach)
    }

    @Test(arguments: [Finish.grape, .lime]) func everyPixelIsAValidPremultipliedColour(finish: Finish) throws {
        renderer.eyeOffset = SIMD2(140, 90)
        deck.player.put(on: finish)
        deck.press(.previous, at: time)
        deck.press(.next, at: time)
        for (index, pixel) in try render().enumerated() {
            let limit = pixel.w * 1.05
            guard pixel.w >= 0, pixel.w <= 1,
                  pixel.x >= 0, pixel.x <= limit,
                  pixel.y >= 0, pixel.y <= limit,
                  pixel.z >= 0, pixel.z <= limit else {
                Issue.record("Invalid colour \(pixel) at (\(index % target.width), \(index / target.width))")
                return
            }
        }
    }

    @Test func theBlockIsSolidAndItsShadowEndsInsideTheWindow() throws {
        let pixels = try render()
        #expect(color(at: Self.bareCase, in: pixels).w == 1)
        #expect(color(at: DeckGeometry.center(of: .display), in: pixels).w == 1)
        for x in 0..<target.width {
            #expect(pixels[x].w < 0.01)
            #expect(pixels[(target.height - 1) * target.width + x].w < 0.01)
        }
    }

    /// The record is on the left, and next to it there is nothing at its height.
    @Test func theDisplayDimsWhenNothingPlays() throws {
        let record = DeckGeometry.center(of: .display) + SIMD2(-21.5, 2.5)
        let bare = DeckGeometry.center(of: .display) + SIMD2(-15.75, -0.5)
        deck.player.isPlaying = true
        let playing = try render()
        deck.player.isPlaying = false
        let paused = try render()
        #expect(color(at: record, in: playing).y > color(at: record, in: paused).y + 0.05)
        #expect(color(at: record, in: paused).y > color(at: bare, in: paused).y + 0.05)
    }

    @Test func pressedKeysGlow() throws {
        let spot = DeckGeometry.center(of: .play) + SIMD2(0, 5.5)
        for finish in Finish.allCases {
            deck.player.put(on: finish)
            let resting = linear(color(at: spot, in: try render())).max()
            deck.press(.play, at: time)
            #expect(linear(color(at: spot, in: try render())).max() > resting * 1.5, "\(finish)")
            deck.release(.play, at: time)
        }
    }

    /// The light under one key does not get to the far corner of the case.
    @Test func aPressedKeyLightsWhatIsAroundIt() throws {
        let resting = try render()
        deck.press(.next, at: time)
        let lit = try render()
        let far = SIMD2(6 - DeckGeometry.blockSize.x / 2, DeckGeometry.blockSize.y / 2 - 6)
        let near = DeckGeometry.center(of: .play)
        #expect(color(at: near, in: lit).z > color(at: near, in: resting).z)
        #expect(color(at: far, in: lit).z - color(at: far, in: resting).z < 0.1)
    }

    /// The edge of the battery stands out ever more.
    @Test func theClearerTheCaseTheMoreShowsThrough() throws {
        let battery = Board.deck.parts.first { $0.kind == .battery }!
        let edge = battery.center + SIMD2(0, battery.size.max() / 2)
        let contrasts = try [0, 0.25, 0.5, 0.75, 1].map { clearness in
            renderer.clearness = Float(clearness)
            let pixels = try render()
            return abs(color(at: edge + SIMD2(0, 2), in: pixels).y - color(at: edge - SIMD2(0, 2), in: pixels).y)
        }
        #expect(contrasts[0] < 0.02)
        #expect(zip(contrasts, contrasts.dropFirst()).allSatisfy(<))
    }

    /// What was drawn before is kept while keys move, so everything that changes it has to be noticed.
    @Test func whatIsKeptIsNeverOutOfDate() throws {
        func change(_ renderer: BlockRenderer) {
            deck.player.put(on: .lime)
            renderer.clearness = 1
            renderer.eyeOffset = SIMD2(20, 0)
        }
        _ = try render()
        change(renderer)
        let changed = try render()
        let fresh = BlockRenderer(view: MetalLayerView(frame: .zero), deck: deck)
        change(fresh)
        #expect(try render(with: fresh) == changed)
    }

    /// A key that has come back up leaves no trace.
    @Test func keysEndUpWhereTheyWere() throws {
        let before = try render()
        deck.press(.previous, at: time)
        #expect(try render() != before)
        deck.release(.previous, at: time)
        run(for: 3)
        #expect(try render() == before)
    }

    /// The lamp is above and to the left, and the daylight from the right is weak.
    @Test func theShadowFallsAwayFromTheLight() throws {
        let pixels = try render()
        let edge = DeckGeometry.blockSize / 2 + 2
        func shade(_ x: Float, _ y: Float) -> Float { color(at: SIMD2(x, y), in: pixels).w }
        #expect(shade(0, -edge.y) > 2 * shade(0, edge.y))
        #expect(shade(edge.x, 0) > 1.5 * shade(-edge.x, 0))
    }

    @Test func everyFinishIsDifferent() throws {
        var looks: [[SIMD4<Float>]] = []
        for finish in Finish.allCases {
            deck.player.put(on: finish)
            let pixels = try render()
            looks.append([Self.bareCase, DeckGeometry.center(of: .play)].map { color(at: $0, in: pixels) })
        }
        for (index, first) in looks.enumerated() {
            for second in looks[(index + 1)...] {
                #expect(zip(first, second).contains { ($0 - $1).max() > 0.02 || ($1 - $0).max() > 0.02 })
            }
        }
    }

    private func linear(_ color: SIMD4<Float>) -> SIMD3<Float> {
        SIMD3(color.x, color.y, color.z).map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
    }
}

private extension SIMD where Scalar == Float {
    func map(_ transform: (Float) -> Float) -> Self {
        var result = self
        for index in indices { result[index] = transform(self[index]) }
        return result
    }
}
