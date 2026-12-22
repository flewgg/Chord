/// The keys of the deck, in the order the shaders draw them.
nonisolated enum Key: Int, CaseIterable {
    case previous
    case play
    case next
    /// It sits in a well like the keys do, but does not go down.
    case display
}
