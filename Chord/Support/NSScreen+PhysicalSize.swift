import AppKit

extension NSScreen {
    private static let typicalPointsPerMillimeter: CGFloat = 5

    private var displayID: CGDirectDisplayID {
        deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as! CGDirectDisplayID
    }

    /// Stays the same when the display is unplugged and comes back.
    var identifier: String? {
        guard let uuid = CGDisplayCreateUUIDFromDisplayID(displayID)?.takeRetainedValue() else { return nil }
        return CFUUIDCreateString(nil, uuid) as String
    }

    var pointsPerMillimeter: CGFloat {
        let density = frame.width / CGDisplayScreenSize(displayID).width
        return (1.5...15).contains(density) ? density : Self.typicalPointsPerMillimeter
    }
}
