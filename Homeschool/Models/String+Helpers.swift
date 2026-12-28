import Foundation

nonisolated extension StringProtocol {
    /// The text without the spaces and line breaks around it.
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }

    /// True when there is nothing to read in the text.
    var isBlank: Bool { trimmed.isEmpty }

    /// True for text that looks like an email address: a name, one "@" and a domain with a dot in it.
    var isEmailAddress: Bool {
        let parts = split(separator: "@", omittingEmptySubsequences: false)
        guard !contains(" "), parts.count == 2, !parts[0].isEmpty else { return false }
        let domain = parts[1]
        return domain.contains(".") && !domain.hasPrefix(".") && !domain.hasSuffix(".")
    }

    /// The first letter as a capital, for the circle that stands for a person: "A" for "asha".
    var firstLetter: String { String(prefix(1)).uppercased() }

    /// The first letters of the first two words, as capitals: "AR" for "Asha Rao".
    var initials: String {
        split(separator: " ").prefix(2).map(\.firstLetter).joined()
    }
}
