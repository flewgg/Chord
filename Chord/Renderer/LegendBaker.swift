import Metal

/// Turns lettering into textures that hold the distance to its outline, one text per slice.
final class LegendBaker {
    private let device: MTLDevice
    private let pipeline: MTLComputePipelineState

    init(device: MTLDevice, library: MTLLibrary) {
        self.device = device
        pipeline = try! device.makeComputePipelineState(function: library.makeFunction(name: "bakeLegend")!)
    }

    /// `size` is that of the largest text, in millimetres.
    func makeTexture(size: SIMD2<Float>, count: Int) -> MTLTexture {
        let extent = Self.extent(of: size)
        let descriptor = MTLTextureDescriptor()
        descriptor.textureType = .type2DArray
        descriptor.pixelFormat = .r16Float
        descriptor.width = extent.width
        descriptor.height = extent.height
        descriptor.arrayLength = count
        descriptor.usage = [.shaderRead, .shaderWrite]
        descriptor.storageMode = .private
        let texture = device.makeTexture(descriptor: descriptor)!
        texture.label = "Legends"
        return texture
    }

    func bake(_ segments: [SIMD4<Float>], size: SIMD2<Float>, slice: Int, of texture: MTLTexture, into commandBuffer: MTLCommandBuffer) {
        var uniforms = LegendUniforms(slice: UInt32(slice), segmentCount: UInt32(segments.count))
        let buffer = device.makeBuffer(bytes: segments, length: MemoryLayout<SIMD4<Float>>.stride * segments.count)
        let encoder = commandBuffer.makeComputeCommandEncoder()!
        encoder.label = "Legend"
        encoder.setComputePipelineState(pipeline)
        encoder.setTexture(texture, index: Int(TextureIndexLegends.rawValue))
        encoder.setBytes(&uniforms, length: MemoryLayout<LegendUniforms>.stride, index: Int(BufferIndexUniforms.rawValue))
        encoder.setBuffer(buffer, offset: 0, index: Int(BufferIndexSegments.rawValue))
        encoder.dispatchThreads(
            Self.extent(of: size), threadsPerThreadgroup: MTLSize(width: pipeline.threadExecutionWidth, height: 8, depth: 1)
        )
        encoder.endEncoding()
    }

    private static func extent(of size: SIMD2<Float>) -> MTLSize {
        let texels = size * LegendTexelsPerMillimeter
        return MTLSize(width: Int(texels.x.rounded(.up)), height: Int(texels.y.rounded(.up)), depth: 1)
    }
}
