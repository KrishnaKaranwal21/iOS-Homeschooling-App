import SwiftUI

/// A symbol and a short text in place of the tasks: a day off, nothing planned, everything done, or no child yet.
struct StatusLine: View {
    let entry: TodayEntry
    let isCompact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: symbol)
                .font(isCompact ? .title3 : .title2)
                .foregroundStyle(Theme.accent)
            Text(entry.statusText)
                .font(isCompact ? .subheadline.weight(.semibold) : .headline)
                .foregroundStyle(Theme.ink)
                .lineLimit(3)
                .minimumScaleFactor(0.85)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var symbol: String {
        if entry.child == nil { return "person.crop.circle.badge.plus" }
        if entry.isDayOff { return "bed.double" }
        return entry.tasks.isEmpty ? "sun.max" : "checkmark.seal.fill"
    }
}
