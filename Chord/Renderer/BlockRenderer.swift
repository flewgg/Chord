import Metal
import QuartzCore

final class BlockRenderer {
    /// From the eye to the top of the block, in millimetres.
    private static let viewingDistance: Float = 420

    let deck: Deck
    let device: MTLDevice
    let commandQueue: MTLCommandQueue

    private let view: MetalLayerView
    private lazy var frames = FrameLoop(layer: view.metalLayer, device: device) { [unowned self] in render($0) }
    private let legendBaker: LegendBaker
    private let restingPipeline: MTLRenderPipelineState
    private let pipeline: MTLRenderPipelineState
    private let shadowPipeline: MTLComputePipelineState
    private let legends: MTLTexture
    private let shadow: MTLTexture
    private let board: MTLTexture
    private let boardPipeline: MTLRenderPipelineState
    /// The block with all of its keys up: how it looks in the light of the room, and in that of the lamps. It is drawn
    /// anew when something changes, and otherwise only the keys that move are.
    private var resting: [MTLTexture] = []
    private var isRestingDrawn = false
    private var restingDye = SIMD3<Float>.zero
    /// Whether something other than the deck itself makes it look different.
    private var needsFrame = false
    /// The lettering, the board, and the shadow of the block never change.
    private var isBaked = false

    /// How clear the plastic of the case is: from 0, solid white, to 1, close to glass.
    var clearness: Float = 0.5 {
        didSet { if clearness != oldValue { redraw() } }
    }

    /// Where the viewer is, in millimetres from the middle of the block. From off to the side more of the
    /// walls show, and the lamp's reflection moves across the case.
    var eyeOffset = SIMD2<Float>.zero {
        didSet { if eyeOffset != oldValue { redraw() } }
    }

    init(view: MetalLayerView, deck: Deck) {
        let device = MTLCreateSystemDefaultDevice()!
        let library = device.makeDefaultLibrary()!

        self.view = view
        self.deck = deck
        self.device = device
        commandQueue = device.makeCommandQueue()!
        legendBaker = LegendBaker(device: device, library: library)
        shadowPipeline = try! device.makeComputePipelineState(function: library.makeFunction(name: "bakeShadow")!)
        restingPipeline = Self.makePipeline(device: device, library: library, fragment: "restingFragment", targetCount: 2)
        pipeline = Self.makePipeline(device: device, library: library, fragment: "blockFragment", targetCount: 1)
        legends = legendBaker.makeTexture(size: DeckGeometry.size(of: .play), count: LegendOutline.symbols.count)
        shadow = Self.makeShadowTexture(device: device)
        boardPipeline = Self.makeBoardPipeline(device: device, library: library)
        board = Self.makeBoardTexture(device: device)
    }

    func setMaximumFrameRate(_ framesPerSecond: Int) {
        frames.setMaximumFrameRate(framesPerSecond)
    }

    func wake() {
        needsFrame = true
        frames.wake()
    }

    private func redraw() {
        isRestingDrawn = false
        wake()
    }

    func encodeFrame(into commandBuffer: MTLCommandBuffer, target: MTLTexture) {
        let windowSize = DeckGeometry.windowSize
        var uniforms = BlockUniforms(
            eye: SIMD3(eyeOffset, Self.viewingDistance),
            dye: deck.player.dye,
            lettering: deck.player.lettering,
            windowSize: windowSize,
            pixelsPerMillimeter: Float(target.width) / windowSize.x,
            scatterDepth: Self.scatterDepth(clearness: clearness),
            displayBrightness: deck.player.brightness
        )
        if !isBaked {
            isBaked = true
            bakeLegends(into: commandBuffer)
            bakeShadow(into: commandBuffer, uniforms: &uniforms)
            drawBoard(into: commandBuffer)
        }
        drawResting(into: commandBuffer, uniforms: &uniforms, width: target.width, height: target.height)

        let keys = Key.allCases.map { key in
            let motion = deck.motions[key.rawValue]
            let isMoving = key == .display || motion.travel != 0 || motion.glow > 0
            return state(of: key, travel: motion.travel, glow: motion.glow, isMoving: isMoving)
        }
        draw(keys, with: pipeline, uniforms: &uniforms, over: resting, into: commandBuffer, targets: [target], label: "Block")
    }

    private func state(of key: Key, travel: Float = 0, glow: Float = 0, isMoving: Bool = false) -> KeyState {
        KeyState(
            center: DeckGeometry.center(of: key),
            halfSize: DeckGeometry.size(of: key) / 2,
            offset: DeckGeometry.offset(of: key),
            tilt: DeckGeometry.tilt(of: key),
            travel: travel,
            glow: glow,
            isMoving: isMoving ? 1 : 0
        )
    }

    private func drawResting(into commandBuffer: MTLCommandBuffer, uniforms: inout BlockUniforms, width: Int, height: Int) {
        if resting.first?.width != width || resting.first?.height != height {
            resting = (0..<2).map { _ in Self.makeRestingTexture(device: device, width: width, height: height) }
            isRestingDrawn = false
        }
        guard !isRestingDrawn || restingDye != uniforms.dye else { return }
        isRestingDrawn = true
        restingDye = uniforms.dye

        let keys = Key.allCases.map { state(of: $0) }
        draw(keys, with: restingPipeline, uniforms: &uniforms, over: [], into: commandBuffer, targets: resting, label: "Block at rest")
    }

    private func draw(
        _ keys: [KeyState], with pipeline: MTLRenderPipelineState, uniforms: inout BlockUniforms, over resting: [MTLTexture],
        into commandBuffer: MTLCommandBuffer, targets: [MTLTexture], label: String
    ) {
        let pass = MTLRenderPassDescriptor()
        for (index, target) in targets.enumerated() {
            pass.colorAttachments[index].texture = target
            pass.colorAttachments[index].loadAction = .dontCare
            pass.colorAttachments[index].storeAction = .store
        }
        let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: pass)!
        encoder.label = label
        encoder.setRenderPipelineState(pipeline)
        encoder.setVertexBytes(&uniforms, length: MemoryLayout<BlockUniforms>.stride, index: Int(BufferIndexUniforms.rawValue))
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<BlockUniforms>.stride, index: Int(BufferIndexUniforms.rawValue))
        encoder.setFragmentBytes(keys, length: MemoryLayout<KeyState>.stride * keys.count, index: Int(BufferIndexKeys.rawValue))
        let dots = deck.dots.words
        encoder.setFragmentBytes(dots, length: MemoryLayout<UInt32>.stride * dots.count, index: Int(BufferIndexDots.rawValue))
        encoder.setFragmentTexture(legends, index: Int(TextureIndexLegends.rawValue))
        encoder.setFragmentTexture(shadow, index: Int(TextureIndexShadow.rawValue))
        encoder.setFragmentTexture(board, index: Int(TextureIndexBoard.rawValue))
        for (texture, index) in zip(resting, [TextureIndexRestingRoom, TextureIndexRestingLamps]) {
            encoder.setFragmentTexture(texture, index: Int(index.rawValue))
        }
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        encoder.endEncoding()
    }

    static func scatterDepth(clearness: Float) -> Float { 0.08 + 15 * pow(clearness, 3) }

    private func bakeLegends(into commandBuffer: MTLCommandBuffer) {
        for (key, symbol) in LegendOutline.symbols {
            legendBaker.bake(
                LegendOutline.segments(of: symbol, on: key), size: DeckGeometry.size(of: key), slice: key.rawValue, of: legends,
                into: commandBuffer
            )
        }
    }

    private func bakeShadow(into commandBuffer: MTLCommandBuffer, uniforms: inout BlockUniforms) {
        let encoder = commandBuffer.makeComputeCommandEncoder()!
        encoder.label = "Shadow"
        encoder.setComputePipelineState(shadowPipeline)
        encoder.setTexture(shadow, index: Int(TextureIndexShadow.rawValue))
        encoder.setBytes(&uniforms, length: MemoryLayout<BlockUniforms>.stride, index: Int(BufferIndexUniforms.rawValue))
        encoder.dispatchThreads(
            MTLSize(width: shadow.width, height: shadow.height, depth: 1),
            threadsPerThreadgroup: MTLSize(width: 8, height: 8, depth: 1)
        )
        encoder.endEncoding()
    }

    /// The circuit board only ever has its keys up or down. In between, one fades into the other.
    private func drawBoard(into commandBuffer: MTLCommandBuffer) {
        let shapes = [false, true].flatMap { BoardDrawing(of: .deck, areKeysDown: $0).shapes }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = board
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = MTLClearColor()
        pass.colorAttachments[0].storeAction = .store
        pass.renderTargetArrayLength = board.arrayLength
        let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: pass)!
        encoder.label = "Board"
        encoder.setRenderPipelineState(boardPipeline)
        let buffer = device.makeBuffer(bytes: shapes, length: MemoryLayout<BoardShape>.stride * shapes.count)
        encoder.setVertexBuffer(buffer, offset: 0, index: Int(BufferIndexShapes.rawValue))
        encoder.setFragmentBuffer(buffer, offset: 0, index: Int(BufferIndexShapes.rawValue))
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: shapes.count)
        encoder.endEncoding()

        let blit = commandBuffer.makeBlitCommandEncoder()!
        blit.generateMipmaps(for: board)
        blit.endEncoding()
    }

    private func render(_ drawable: CAMetalDrawable) -> Bool {
        let looksDifferent = deck.advance(to: ProcessInfo.processInfo.systemUptime)
        guard looksDifferent || needsFrame else { return deck.isMoving }
        needsFrame = false

        let commandBuffer = commandQueue.makeCommandBuffer()!
        encodeFrame(into: commandBuffer, target: drawable.texture)
        commandBuffer.present(drawable)
        commandBuffer.commit()

        return deck.isMoving
    }

    private static func makeShadowTexture(device: MTLDevice) -> MTLTexture {
        let size = DeckGeometry.windowSize * ShadowTexelsPerMillimeter
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .r16Float, width: Int(size.x.rounded(.up)), height: Int(size.y.rounded(.up)), mipmapped: false
        )
        descriptor.usage = [.shaderRead, .shaderWrite]
        descriptor.storageMode = .private
        let texture = device.makeTexture(descriptor: descriptor)!
        texture.label = "Shadow"
        return texture
    }

    private static func makeBoardTexture(device: MTLDevice) -> MTLTexture {
        let size = DeckGeometry.blockSize * BoardTexelsPerMillimeter
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba8Unorm_srgb, width: Int(size.x.rounded(.up)), height: Int(size.y.rounded(.up)), mipmapped: true
        )
        descriptor.textureType = .type2DArray
        descriptor.arrayLength = 2 * Int(BoardSliceKeysDown)
        descriptor.usage = [.shaderRead, .renderTarget]
        descriptor.storageMode = .private
        let texture = device.makeTexture(descriptor: descriptor)!
        texture.label = "Board"
        return texture
    }

    private static func makeBoardPipeline(device: MTLDevice, library: MTLLibrary) -> MTLRenderPipelineState {
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.label = "Board"
        descriptor.vertexFunction = library.makeFunction(name: "boardVertex")
        descriptor.fragmentFunction = library.makeFunction(name: "boardFragment")
        descriptor.inputPrimitiveTopology = .triangle
        let attachment = descriptor.colorAttachments[0]!
        attachment.pixelFormat = .rgba8Unorm_srgb
        attachment.isBlendingEnabled = true
        attachment.sourceRGBBlendFactor = .one
        attachment.sourceAlphaBlendFactor = .one
        attachment.destinationRGBBlendFactor = .oneMinusSourceAlpha
        attachment.destinationAlphaBlendFactor = .oneMinusSourceAlpha
        return try! device.makeRenderPipelineState(descriptor: descriptor)
    }

    private static func makeRestingTexture(device: MTLDevice, width: Int, height: Int) -> MTLTexture {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: FrameLoop.pixelFormat, width: width, height: height, mipmapped: false
        )
        descriptor.usage = [.shaderRead, .renderTarget]
        descriptor.storageMode = .private
        let texture = device.makeTexture(descriptor: descriptor)!
        texture.label = "Block at rest"
        return texture
    }

    private static func makePipeline(
        device: MTLDevice, library: MTLLibrary, fragment: String, targetCount: Int
    ) -> MTLRenderPipelineState {
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.label = fragment
        descriptor.vertexFunction = library.makeFunction(name: "blockVertex")
        descriptor.fragmentFunction = library.makeFunction(name: fragment)
        for index in 0..<targetCount { descriptor.colorAttachments[index].pixelFormat = FrameLoop.pixelFormat }
        return try! device.makeRenderPipelineState(descriptor: descriptor)
    }
}
