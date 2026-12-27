import Foundation

/// What kind of work a task is. Plans saved by older versions have no type and count as new learning.
enum TaskType: String, Codable, CaseIterable, Identifiable {
    /// The next topic in syllabus order.
    case new
    /// Going back over a topic the child has already finished (spaced revision, more of it as the exam nears).
    case revision
    /// Previous year questions for a finished chapter. Not planned until a verified NIOS question bank exists.
    case practice

    var id: String { rawValue }

    /// The short label shown on a task, or nil for new learning, which needs none.
    var label: String? {
        switch self {
        case .new: nil
        case .revision: "Revision"
        case .practice: "Past papers"
        }
    }
}
