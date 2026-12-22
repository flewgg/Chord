import AppKit
import simd

/// Two windows: an invisible one as large as the block, which takes the clicks, and one on top of it that draws
/// the block and its shadow and lets every click through.
final class BlockWindowController: NSWindowController, NSWindowDelegate {
    private static let screenMargin: CGFloat = 12
    private static let bottomOffset: CGFloat = 24
    /// In millimetres. On a large display the edges are so far off to the side that the plastic would lose
    /// the light, so the viewer leans along.
    private static let farthestEyeOffset: Float = 70

    let deck: Deck
    private let renderer: BlockRenderer
    let canvas: NSWindow
    /// Stays where it is when the block changes size, so that its sliders do not run away from the pointer.
    var controls: ControlsPanel?
    /// Called with the record to put on when a key skips to it.
    var onSkip: ((Finish) -> Void)?

    /// 1 is the size of the real thing.
    var scale: CGFloat = 1 {
        didSet { if scale != oldValue, window!.isVisible { resize(on: window!.screen ?? NSScreen.main!) } }
    }

    var finish: Finish {
        get { deck.player.record }
        set {
            deck.player.put(on: newValue)
            renderer.wake()
        }
    }

    var clearness: Float {
        get { renderer.clearness }
        set { renderer.clearness = newValue }
    }

    init(finish: Finish) {
        deck = Deck(record: finish)
        let metalView = MetalLayerView(frame: .zero)
        renderer = BlockRenderer(view: metalView, deck: deck)
        canvas = Self.makePanel()
        super.init(window: Self.makePanel())

        canvas.contentView = metalView
        canvas.ignoresMouseEvents = true
        let keys = KeysView()
        keys.onPress = { [unowned self] in press($0) }
        keys.onRelease = { [unowned self] in release($0) }
        window!.contentView = keys
        // Set on purpose: left alone, a window without a picture lets clicks through.
        window!.ignoresMouseEvents = false
        window!.delegate = self
        window!.addChildWindow(canvas, ordered: .above)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Puts the block at the bottom of a display, along with its controls.
    func present(on screen: NSScreen = .main!) {
        let size = blockSize(on: screen)
        fit(on: screen, around: CGPoint(
            x: screen.visibleFrame.midX,
            y: screen.visibleFrame.minY + Self.bottomOffset + size.height / 2
        ))
        window!.orderFrontRegardless()
        if let controls, controls.isShown { controls.place(beside: window!.frame, on: screen) }
        renderer.wake()
    }

    func press(_ key: Key) {
        deck.press(key, at: ProcessInfo.processInfo.systemUptime)
        switch key {
        case .previous: onSkip?(finish.previous)
        case .play: deck.player.isPlaying.toggle()
        case .next: onSkip?(finish.next)
        case .display: break
        }
        renderer.wake()
    }

    func release(_ key: Key) {
        deck.release(key, at: ProcessInfo.processInfo.systemUptime)
        renderer.wake()
    }

    private static func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.title = String(localized: "Chord")
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        return panel
    }

    private func blockSize(on screen: NSScreen) -> CGSize {
        let size = DeckGeometry.blockSize
        let density = screen.pointsPerMillimeter
        let natural = CGSize(width: CGFloat(size.x) * density, height: CGFloat(size.y) * density)
        let room = screen.visibleFrame.insetBy(dx: Self.screenMargin, dy: Self.screenMargin).size
        let fitted = min(scale, room.width / natural.width, room.height / natural.height)
        return CGSize(width: (natural.width * fitted).rounded(), height: (natural.height * fitted).rounded())
    }

    /// Grows away from the controls, and never off the screen.
    private func resize(on screen: NSScreen) {
        let block = window!.frame
        let size = blockSize(on: screen)
        let controls = self.controls?.isShown == true ? self.controls : nil
        let panel = controls?.frame
        var center = CGPoint(x: block.midX, y: block.midY)
        if let glass = controls?.glassFrame {
            if glass.minX >= block.maxX { center.x = block.maxX - size.width / 2 }
            if glass.maxX <= block.minX { center.x = block.minX + size.width / 2 }
            if glass.minY >= block.maxY { center.y = block.maxY - size.height / 2 }
            if glass.maxY <= block.minY { center.y = block.minY + size.height / 2 }
        }
        let room = screen.visibleFrame.insetBy(
            dx: Self.screenMargin + size.width / 2 - 1, dy: Self.screenMargin + size.height / 2 - 1
        )
        center.x = min(max(center.x, room.minX), room.maxX)
        center.y = min(max(center.y, room.minY), room.maxY)
        fit(on: screen, around: center)
        if let controls, let panel { controls.setFrame(panel, display: true) }
    }

    private func fit(on screen: NSScreen, around center: CGPoint? = nil) {
        let window = window!
        let center = center ?? CGPoint(x: window.frame.midX, y: window.frame.midY)
        let size = blockSize(on: screen)
        let frame = CGRect(
            x: (center.x - size.width / 2).rounded(), y: (center.y - size.height / 2).rounded(),
            width: size.width, height: size.height
        )
        let margin = (DeckGeometry.windowSize - DeckGeometry.blockSize) / 2
        let pointsPerMillimeter = size.width / CGFloat(DeckGeometry.blockSize.x)
        renderer.setMaximumFrameRate(screen.maximumFramesPerSecond)
        window.setFrame(frame, display: true)
        canvas.setFrame(
            frame.insetBy(dx: -(CGFloat(margin.x) * pointsPerMillimeter).rounded(), dy: -(CGFloat(margin.y) * pointsPerMillimeter).rounded()),
            display: true
        )
        moveEye()
        renderer.wake()
    }

    /// The viewer sits in front of the middle of the screen, wherever the block is.
    private func moveEye() {
        let block = window!.frame
        guard let screen = window!.screen else { return }
        let density = screen.pointsPerMillimeter
        let offset = SIMD2(
            Float((screen.frame.midX - block.midX) / density),
            Float((screen.frame.midY - block.midY) / density)
        )
        renderer.eyeOffset = offset / (1 + simd_length_squared(offset / Self.farthestEyeOffset)).squareRoot()
    }

    func windowDidMove(_ notification: Notification) {
        moveEye()
    }

    func windowDidChangeScreen(_ notification: Notification) {
        guard window!.isVisible, let screen = window!.screen else { return }
        fit(on: screen)
    }

    func windowDidChangeBackingProperties(_ notification: Notification) {
        renderer.wake()
    }
}
