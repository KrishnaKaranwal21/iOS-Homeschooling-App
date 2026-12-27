import Foundation

nonisolated extension StringProtocol {
    /// The text without the spaces and line breaks around it.
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }

    /// True when there is nothing to read in the text.
    var isBlank: Bool { trimmed.isEmpty }

    /// The first letter as a capital, for the circle that stands for a person: "A" for "asha".
    var firstLetter: String { String(prefix(1)).uppercased() }
}
