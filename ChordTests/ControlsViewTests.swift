import AppKit
import Testing
@testable import Chord

@MainActor
struct ControlsViewTests {
    private let preferences = Preferences(defaults: InMemoryDefaults())
    private let view: ControlsView

    init() {
        view = ControlsView(preferences: preferences)
        preferences.onChange = { [view] in view.refresh() }
    }

    private func control<Control: NSControl>(_ name: String) throws -> Control {
        func search(_ view: NSView) -> Control? {
            if let control = view as? Control, control.accessibilityLabel() == name || (control as? NSButton)?.title == name { return control }
            return view.subviews.lazy.compactMap(search).first
        }
        return try #require(search(view))
    }

    private func move(_ name: String, to position: Double) throws {
        let slider: NSSlider = try control(name)
        slider.doubleValue = position
        slider.sendAction(slider.action, to: slider.target)
    }

    @Test(arguments: Finish.allCases) func everyFinishCanBeChosen(finish: Finish) throws {
        let button: NSButton = try control(finish.name)
        button.performClick(nil)
        #expect(preferences.finish == finish)
        #expect(button.state == .on)
        for other in Finish.allCases where other != finish {
            let button: NSButton = try control(other.name)
            #expect(button.state == .off)
        }
    }

    @Test func theCaseGetsClearer() throws {
        try move("Clearness", to: 0.8)
        #expect(preferences.clearness == 0.8)
    }

    @Test func theSizeSettlesOnThatOfTheRealThing() throws {
        try move("Size", to: 1)
        #expect(preferences.scale == 2)
        try move("Size", to: -1)
        #expect(preferences.scale == 0.5)
        try move("Size", to: 0.03)
        #expect(preferences.scale == 1)
    }
}
