/// The letters a circuit board is printed with: single strokes, on a grid 4 wide and 6 high. Every two digits are a
/// point, and a space lifts the pen.
nonisolated enum StrokeFont {
    static let height: Float = 6
    private static let advance: Float = 5.6

    private static let glyphs: [Character: String] = [
        "A": "0004264440 0242", "B": "00063645443303 334241300010", "C": "4536160501103041", "D": "00063645413000",
        "E": "46060040 0333", "F": "460600 0333", "G": "45361605011030414323", "H": "0006 4046 0343",
        "I": "1030 2026 1636", "J": "4641301001", "K": "0006 4602 1340", "L": "060040", "M": "0006234640",
        "N": "00064046", "O": "103041453616050110", "P": "00063645443303", "Q": "103041453616050110 2240",
        "R": "00063645443303 2340", "S": "453616050413334241301001", "T": "0646 2620", "U": "060110304146",
        "V": "062046", "W": "0610233046", "X": "0046 0640", "Y": "062346 2320", "Z": "06460040",
        "0": "103041453616050110", "1": "152620 1030", "2": "05163645440040", "3": "05163645443313 334241301001",
        "4": "30360242", "5": "460603334241301001", "6": "4536160501103041423303", "7": "064610",
        "8": "13040516364544331302011030414233", "9": "0110304145361605041343",
        "-": "0343", "+": "0343 2125", ".": "2020", "/": "0046", ":": "2121 2525", " ": "",
    ]

    /// The strokes of a line of text, centred, in units of the grid.
    static func strokes(of text: String) -> [[SIMD2<Float>]] {
        let start = SIMD2(-(Float(text.count) * advance - (advance - 4)) / 2, -height / 2)
        return text.uppercased().enumerated().flatMap { index, character in
            glyphs[character]!.split(separator: " ").map { stroke in
                let digits = stroke.map { Float($0.wholeNumberValue!) }
                return stride(from: 0, to: digits.count, by: 2).map {
                    start + SIMD2(Float(index) * advance + digits[$0], digits[$0 + 1])
                }
            }
        }
    }
}
