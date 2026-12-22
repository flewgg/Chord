import Foundation

/// Everything that can be configured, and remembered.
final class Preferences {
    static let scales: ClosedRange<Double> = 0.5...2

    /// 1 is the size of the real thing.
    var scale: Double { didSet { save(scale, for: "Scale") } }
    var finish: Finish { didSet { save(finish.rawValue, for: "Finish") } }
    /// How clear the white plastic is, from 0 to 1.
    var clearness: Float { didSet { save(clearness, for: "Clearness") } }
    /// The display the block opens on, or nil for the main one.
    var display: String? { didSet { save(display, for: "Display") } }
    var showsControls: Bool { didSet { save(showsControls, for: "ShowsControls") } }

    var onChange: (() -> Void)?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let scale = defaults.object(forKey: "Scale") as? Double ?? 1
        self.scale = min(max(scale, Self.scales.lowerBound), Self.scales.upperBound)
        finish = defaults.string(forKey: "Finish").flatMap(Finish.init) ?? .grape
        clearness = defaults.object(forKey: "Clearness") as? Float ?? 0.5
        display = defaults.string(forKey: "Display")
        showsControls = defaults.object(forKey: "ShowsControls") as? Bool ?? true
    }

    private func save(_ value: Any?, for key: String) {
        defaults.set(value, forKey: key)
        onChange?()
    }
}
