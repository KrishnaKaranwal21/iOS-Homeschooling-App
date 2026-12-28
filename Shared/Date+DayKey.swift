import Foundation

nonisolated extension Date {
    /// The day as text, for example "2026-12-18". Saved data, the widgets and the server use it, so it must never change.
    func dayKey(in calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: self)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}
