import AppKit
import simd

/// Takes the clicks on the block. A click on a key presses it, and anywhere else it takes hold of the block.
final class KeysView: NSView {
    var onPress: ((Key) -> Void)?
    var onRelease: ((Key) -> Void)?
    private var pressedKey: Key?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        let place = convert(event.locationInWindow, from: nil)
        let share = SIMD2(Float(place.x / bounds.width), Float(place.y / bounds.height)) - 0.5
        switch DeckGeometry.key(at: share * DeckGeometry.blockSize) {
        case nil, .display:
            window!.performDrag(with: event)
        case let key?:
            pressedKey = key
            onPress?(key)
        }
    }

    override func mouseUp(with event: NSEvent) {
        guard let key = pressedKey else { return }
        pressedKey = nil
        onRelease?(key)
    }
}
