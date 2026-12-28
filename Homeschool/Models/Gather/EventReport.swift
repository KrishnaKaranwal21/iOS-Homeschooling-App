import Foundation

/// A parent's report about an event, as it is saved on this device.
struct EventReport: Codable {
    var id = UUID()
    let eventKey: String
    let eventTitle: String
    let reason: EventReportReason
    let details: String
    let createdAt: Date
}

/// Why a parent reports an event. The texts are shown in the form and saved with the report.
enum EventReportReason: String, CaseIterable, Identifiable, Codable {
    case inaccurate = "Incorrect or misleading details"
    case spam = "Spam or promotion"
    case inappropriate = "Inappropriate content"
    case safety = "Safety concern"
    case other = "Something else"
    var id: String { rawValue }
}
