import AppKit

/// The colours of the keys, and under them the sliders.
final class ControlsView: NSStackView {
    private static let width: CGFloat = 200
    private static let padding: CGFloat = 20
    private static let spacing: CGFloat = 16
    /// How close to its real size the block has to get to settle on it.
    private static let snapDistance = 0.05

    private let preferences: Preferences
    private let samples = Finish.allCases.map { SampleButton($0) }
    /// Doubling and halving the size are equally far from the middle, where it is that of the real thing.
    private let size = LabeledSlider(String(localized: "Size"), in: -1...1)
    private let clearness = LabeledSlider(String(localized: "Clearness"), in: 0...1)

    init(preferences: Preferences) {
        self.preferences = preferences
        super.init(frame: .zero)
        orientation = .vertical
        spacing = Self.spacing
        edgeInsets = NSEdgeInsets(top: Self.padding, left: Self.padding, bottom: Self.padding, right: Self.padding)

        for sample in samples {
            sample.target = self
            sample.action = #selector(selectFinish(_:))
        }
        size.slider.target = self
        size.slider.action = #selector(changeSize(_:))
        clearness.slider.target = self
        clearness.slider.action = #selector(changeClearness(_:))

        let palette = NSStackView(views: samples)
        palette.distribution = .equalSpacing
        let separator = NSBox()
        separator.boxType = .separator
        for row in [palette, separator, size, clearness] {
            addArrangedSubview(row)
            // The rings of the outer beads stick out, so that the beads themselves line up with the rest.
            let overhang = row == palette ? 2 * SampleButton.inset : 0
            row.widthAnchor.constraint(equalToConstant: Self.width + overhang).isActive = true
        }
        refresh()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func refresh() {
        for sample in samples { sample.state = sample.finish == preferences.finish ? .on : .off }
        size.show(log2(preferences.scale), as: preferences.scale)
        clearness.show(Double(preferences.clearness), as: Double(preferences.clearness))
    }

    @objc private func selectFinish(_ sender: SampleButton) {
        preferences.finish = sender.finish
    }

    @objc private func changeSize(_ sender: NSSlider) {
        let isRealSize = abs(sender.doubleValue) < Self.snapDistance
        if isRealSize && preferences.scale != 1 {
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
        preferences.scale = isRealSize ? 1 : exp2(sender.doubleValue)
    }

    @objc private func changeClearness(_ sender: NSSlider) {
        preferences.clearness = sender.floatValue
    }
}

/// A slider under its name and its value.
private final class LabeledSlider: NSStackView {
    let slider: NSSlider
    private let value = NSTextField(labelWithString: "")

    init(_ title: String, in range: ClosedRange<Double>) {
        slider = NSSlider(value: range.lowerBound, minValue: range.lowerBound, maxValue: range.upperBound, target: nil, action: nil)
        super.init(frame: .zero)
        orientation = .vertical
        spacing = 6
        slider.setAccessibilityLabel(title)
        value.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        value.textColor = .secondaryLabelColor

        let labels = NSStackView(views: [NSTextField(labelWithString: title), value])
        labels.distribution = .equalSpacing
        for row in [labels, slider] {
            addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: widthAnchor).isActive = true
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func show(_ position: Double, as fraction: Double) {
        slider.doubleValue = position
        value.stringValue = fraction.formatted(.percent.precision(.fractionLength(0)))
    }
}

/// A bead of the plastic the keys are made of.
private final class SampleButton: NSButton {
    private static let diameter: CGFloat = 28
    private static let ringWidth: CGFloat = 2
    /// From the outside of the ring to the bead.
    static let inset: CGFloat = 4

    let finish: Finish

    init(_ finish: Finish) {
        self.finish = finish
        super.init(frame: .zero)
        setButtonType(.radio)
        title = finish.name
        toolTip = finish.name
        widthAnchor.constraint(equalToConstant: Self.diameter).isActive = true
        heightAnchor.constraint(equalToConstant: Self.diameter).isActive = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ dirtyRect: NSRect) {
        if state == .on {
            let ring = NSBezierPath(ovalIn: bounds.insetBy(dx: Self.ringWidth / 2, dy: Self.ringWidth / 2))
            ring.lineWidth = Self.ringWidth
            NSColor.labelColor.setStroke()
            ring.stroke()
        }
        let bead = NSBezierPath(ovalIn: bounds.insetBy(dx: Self.inset, dy: Self.inset))
        let light = finish.color.blended(withFraction: 0.25, of: .white)!
        let shade = finish.color.blended(withFraction: 0.12, of: .black)!
        NSGradient(starting: light, ending: shade)!.draw(in: bead, angle: isFlipped ? 90 : -90)
    }
}

private extension Finish {
    /// The plastic held against a white light.
    var color: NSColor {
        let light = CGColor(
            colorSpace: CGColorSpace(name: CGColorSpace.linearSRGB)!,
            components: [CGFloat(dye.x), CGFloat(dye.y), CGFloat(dye.z), 1]
        )!
        return NSColor(cgColor: light)!.usingColorSpace(.sRGB)!
    }
}
