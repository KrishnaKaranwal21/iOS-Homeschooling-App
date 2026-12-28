nonisolated extension Set {
    /// Puts the element in, or takes it out when it is already there.
    mutating func toggle(_ element: Element) {
        if remove(element) == nil { insert(element) }
    }
}
