import AppKit

/// A pane of glass with the sliders on it. It moves along with the block, and can be put anywhere around it.
final class ControlsPanel: NSPanel {
    private static let gap: CGFloat = 14
    private static let margin: CGFloat = 24
    private static let cornerRadius: CGFloat = 26
    private static let fadeDuration: TimeInterval = 0.18

    /// Where the glass is, without the empty space around it that its shadow needs.
    var glassFrame: CGRect { frame.insetBy(dx: Self.margin, dy: Self.margin) }

    private(set) var isShown = false
    private let controls: ControlsView

    init(preferences: Preferences) {
        controls = ControlsView(preferences: preferences)
        controls.setFrameSize(controls.fittingSize)
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        title = String(localized: "Chord Controls")
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .floating
        hidesOnDeactivate = false
        isMovableByWindowBackground = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let pane = Self.makePane(holding: controls)
        pane.setFrameOrigin(CGPoint(x: Self.margin, y: Self.margin))
        setContentSize(CGSize(width: pane.frame.width + 2 * Self.margin, height: pane.frame.height + 2 * Self.margin))
        contentView!.addSubview(pane)
    }

    /// Only the system can show what is behind a window without recording the screen, so the glass is its own. Before
    /// macOS 26 it was frosted.
    private static func makePane(holding controls: ControlsView) -> NSView {
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView(frame: controls.frame)
            glass.cornerRadius = cornerRadius
            glass.contentView = controls
            return glass
        }
        let frosted = NSVisualEffectView(frame: controls.frame)
        frosted.material = .hudWindow
        frosted.state = .active
        frosted.wantsLayer = true
        frosted.layer!.cornerRadius = cornerRadius
        frosted.layer!.cornerCurve = .continuous
        frosted.layer!.masksToBounds = true
        frosted.addSubview(controls)
        return frosted
    }

    func refresh() {
        controls.refresh()
    }

    func show(beside block: NSWindow) {
        guard !isShown else { return }
        isShown = true
        if parent == nil {
            place(beside: block.frame, on: block.screen ?? .main!)
            alphaValue = 0
            block.addChildWindow(self, ordered: .above)
        }
        fade(to: 1)
    }

    func hide() {
        guard isShown else { return }
        isShown = false
        fade(to: 0) { [weak self] in
            guard let self, !self.isShown else { return }
            self.parent?.removeChildWindow(self)
            self.orderOut(nil)
        }
    }

    /// To the right of the block if there is room, or else to the left.
    func place(beside block: CGRect, on screen: NSScreen) {
        let screen = screen.visibleFrame
        let size = glassFrame.size
        let right = block.maxX + Self.gap
        let left = block.minX - Self.gap - size.width
        let x = right + size.width <= screen.maxX || left < screen.minX ? min(right, screen.maxX - size.width) : left
        let y = min(max(block.midY - size.height / 2, screen.minY), screen.maxY - size.height)
        setFrameOrigin(CGPoint(x: (x - Self.margin).rounded(), y: (y - Self.margin).rounded()))
    }

    private func fade(to alpha: CGFloat, completion: (@MainActor @Sendable () -> Void)? = nil) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = Self.fadeDuration
            animator().alphaValue = alpha
        } completionHandler: {
            MainActor.assumeIsolated { completion?() }
        }
    }
}
