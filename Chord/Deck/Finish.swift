import Foundation

/// The colours of the keys: those of the iMac G3.
nonisolated enum Finish: String, CaseIterable {
    case bondiBlue
    case blueberry
    case grape
    case tangerine
    case lime
    case strawberry

    /// How much red, green and blue is left of white light that has gone through the plastic once.
    var dye: SIMD3<Float> {
        switch self {
        case .bondiBlue: SIMD3(0.018, 0.420, 0.520)
        case .blueberry: SIMD3(0.040, 0.300, 0.800)
        case .tangerine: SIMD3(0.980, 0.215, 0.012)
        case .lime: SIMD3(0.170, 0.560, 0.025)
        case .strawberry: SIMD3(0.900, 0.060, 0.200)
        case .grape: SIMD3(0.300, 0.090, 0.700)
        }
    }

    /// The colour the letters are moulded in, always much lighter than the key. The two dark plastics wear their opposite:
    /// grape and lime, blueberry and tangerine. An opposite as light as the key itself would flicker, so the rest wear white.
    var lettering: SIMD3<Float> {
        switch self {
        case .grape: SIMD3(0.560, 0.880, 0.030)
        case .blueberry: SIMD3(0.960, 0.370, 0.010)
        case .bondiBlue, .tangerine, .lime, .strawberry: SIMD3(0.940, 0.940, 0.920)
        }
    }

    var name: String {
        switch self {
        case .bondiBlue: String(localized: "Bondi Blue")
        case .blueberry: String(localized: "Blueberry")
        case .grape: String(localized: "Grape")
        case .tangerine: String(localized: "Tangerine")
        case .lime: String(localized: "Lime")
        case .strawberry: String(localized: "Strawberry")
        }
    }

    var next: Finish { Self.allCases[(index + 1) % Self.allCases.count] }
    var previous: Finish { Self.allCases[(index + Self.allCases.count - 1) % Self.allCases.count] }

    private var index: Int { Self.allCases.firstIndex(of: self)! }

    /// How many times next has to be pressed to get to another one.
    func steps(to other: Finish) -> Int {
        (other.index - index + Self.allCases.count) % Self.allCases.count
    }
}
