import Foundation
import Testing
@testable import Chord

@MainActor
struct PreferencesTests {
    private let defaults = InMemoryDefaults()

    @Test func everythingLooksAfterItselfAtFirst() {
        let preferences = Preferences(defaults: defaults)
        #expect(preferences.scale == 1)
        #expect(preferences.finish == .grape)
        #expect(preferences.clearness == 0.5)
        #expect(preferences.showsControls)
    }

    @Test func changesAreAnnouncedAndRemembered() {
        let preferences = Preferences(defaults: defaults)
        var changeCount = 0
        preferences.onChange = { changeCount += 1 }
        preferences.scale = 1.5
        preferences.finish = .lime
        preferences.clearness = 0.8
        preferences.showsControls = false
        preferences.display = "A display"
        #expect(changeCount == 5)

        let reopened = Preferences(defaults: defaults)
        #expect(reopened.scale == 1.5)
        #expect(reopened.finish == .lime)
        #expect(reopened.clearness == 0.8)
        #expect(!reopened.showsControls)
        #expect(reopened.display == "A display")
    }

    @Test func sizesOutOfReachAreBroughtBack() {
        defaults.set(40.0 as Any, forKey: "Scale")
        #expect(Preferences(defaults: defaults).scale == Preferences.scales.upperBound)
    }
}
