import AppKit
import Testing
@testable import Chord

@MainActor
struct BlockWindowControllerTests {
    private let block = BlockWindowController(finish: .grape)

    @Test func onlyTheBlockItselfTakesClicks() throws {
        block.present()
        defer { block.close() }
        let window = try #require(block.window)
        #expect(!window.ignoresMouseEvents)
        #expect(block.canvas.ignoresMouseEvents)
        #expect(block.canvas.frame.contains(window.frame))
        #expect(abs(Float(window.frame.width / window.frame.height) - DeckGeometry.blockSize.x / DeckGeometry.blockSize.y) < 0.02)
    }

    /// Sends a click to the middle of a key.
    private func send(_ type: NSEvent.EventType, to key: Key) throws {
        let window = try #require(block.window)
        let place = DeckGeometry.center(of: key) / DeckGeometry.blockSize + 0.5
        let event = try #require(NSEvent.mouseEvent(
            with: type, location: CGPoint(x: CGFloat(place.x) * window.frame.width, y: CGFloat(place.y) * window.frame.height),
            modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
        ))
        window.sendEvent(event)
    }

    @Test func clicksPressTheKeys() throws {
        block.present()
        defer { block.close() }
        var skips: [Finish] = []
        block.onSkip = { skips.append($0) }
        for key in [Key.previous, .play, .next] {
            try send(.leftMouseDown, to: key)
            #expect(block.deck.motions.map(\.isPressed) == Key.allCases.map { $0 == key })
            try send(.leftMouseUp, to: key)
            #expect(block.deck.motions.allSatisfy { !$0.isPressed })
        }
        #expect(skips == [.blueberry, .tangerine])
        #expect(!block.deck.player.isPlaying)
    }

    @Test func thePictureFollowsTheBlock() throws {
        block.present()
        defer { block.close() }
        let window = try #require(block.window)
        let offset = block.canvas.frame.minX - window.frame.minX
        window.setFrameOrigin(CGPoint(x: window.frame.minX + 60, y: window.frame.minY + 40))
        #expect(block.canvas.frame.minX - window.frame.minX == offset)
        block.scale = 1.5
        #expect(abs(block.canvas.frame.midX - window.frame.midX) <= 1)
        #expect(abs(block.canvas.frame.midY - window.frame.midY) <= 1)
    }

    @Test func theControlsAppearNextToTheBlockAndCanBeHidden() throws {
        let controls = try presentWithControls()
        defer { block.close() }
        let window = try #require(block.window)
        #expect(controls.isVisible)
        #expect(controls.parent == window)
        #expect(!controls.glassFrame.intersects(window.frame))
        #expect(!controls.canBecomeKey)

        controls.hide()
        #expect(!controls.isShown)
        controls.show(beside: window)
        #expect(controls.isShown && controls.isVisible)
    }

    /// Otherwise the slider for the size would move while it is being dragged.
    @Test(arguments: [0.6, 1.8]) func theControlsStayPutWhenTheBlockChangesSize(scale: CGFloat) throws {
        let controls = try presentWithControls()
        defer { block.close() }
        let window = try #require(block.window)
        let frame = controls.frame
        let width = window.frame.width
        block.scale = scale
        #expect(controls.frame == frame)
        #expect(abs(window.frame.width / width - scale) < 0.02)
        #expect(!controls.glassFrame.intersects(window.frame))
        #expect(try #require(window.screen).visibleFrame.contains(window.frame))
    }

    @Test func theBlockAndItsControlsMoveToAnotherDisplay() throws {
        let controls = try presentWithControls()
        defer { block.close() }
        let window = try #require(block.window)
        for screen in NSScreen.screens {
            block.present(on: screen)
            #expect(screen.visibleFrame.contains(window.frame))
            #expect(screen.visibleFrame.contains(controls.glassFrame))
            #expect(!controls.glassFrame.intersects(window.frame))
            let width = window.frame.width / screen.pointsPerMillimeter
            #expect(abs(width - CGFloat(DeckGeometry.blockSize.x)) < 0.5)
        }
        #expect(Set(NSScreen.screens.map(\.identifier)).count == NSScreen.screens.count)
    }

    private func presentWithControls() throws -> ControlsPanel {
        let controls = ControlsPanel(preferences: Preferences(defaults: InMemoryDefaults()))
        block.controls = controls
        block.present()
        controls.show(beside: try #require(block.window))
        return controls
    }
}
