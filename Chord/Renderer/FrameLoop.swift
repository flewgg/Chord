import QuartzCore

/// Draws into a layer for as long as something moves, and rests after that.
final class FrameLoop: NSObject {
    static let pixelFormat: MTLPixelFormat = .rgba16Float

    private let displayLink: CAMetalDisplayLink
    /// Says whether there is more to come.
    private let draw: (CAMetalDrawable) -> Bool

    init(layer: CAMetalLayer, device: MTLDevice, draw: @escaping (CAMetalDrawable) -> Bool) {
        layer.device = device
        layer.pixelFormat = Self.pixelFormat
        layer.colorspace = CGColorSpace(name: CGColorSpace.extendedSRGB)
        layer.isOpaque = false
        displayLink = CAMetalDisplayLink(metalLayer: layer)
        self.draw = draw
        super.init()
        displayLink.delegate = self
        displayLink.preferredFrameLatency = 1
        displayLink.isPaused = true
    }

    func setMaximumFrameRate(_ framesPerSecond: Int) {
        let rate = Float(framesPerSecond)
        displayLink.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: rate, preferred: rate)
    }

    func wake() {
        guard displayLink.isPaused else { return }
        displayLink.isPaused = false
        displayLink.add(to: .main, forMode: .common)
    }
}

extension FrameLoop: @preconcurrency CAMetalDisplayLinkDelegate {
    func metalDisplayLink(_ link: CAMetalDisplayLink, needsUpdate update: CAMetalDisplayLink.Update) {
        guard !draw(update.drawable) else { return }
        displayLink.isPaused = true
        displayLink.remove(from: .main, forMode: .common)
    }
}
