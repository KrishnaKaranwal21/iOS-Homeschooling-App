import SwiftUI

/// The button for one learning day, in the row on Home and in the day planner: its name, a coloured line and the planned time.
struct DayTile: View {
    static let spacing: CGFloat = 6
    static let rowHeight: CGFloat = 90

    let day: String
    let minutes: Int
    /// The tile's place in the row. Neighbours are tilted a little differently.
    let index: Int
    let width: CGFloat
    let isSelected: Bool
    let onSelect: () -> Void

    /// Up to four tiles share the row. More tiles have a fixed width, and the row scrolls.
    static func width(dayCount: Int, rowWidth: CGFloat) -> CGFloat {
        guard dayCount <= 4 else { return 74 }
        let count = CGFloat(max(1, dayCount))
        let freeWidth = rowWidth - (count - 1) * spacing - 6
        return min(82, max(48, freeWidth / count))
    }

    var body: some View {
        Button(action: onSelect) { tile }
            .buttonStyle(.plain)
            .accessibilityLabel("\(WeeklyPlan.fullName(of: day)), \(LearningProgress.duration(minutes)) planned")
            .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var tile: some View {
        VStack(spacing: 6) {
            Text(day.uppercased()).scaledFont(17, weight: .heavy, maxScale: 1.15)
            Capsule().fill(Color(hex: 0xF0959F)).frame(width: 22, height: 5)
            Text(LearningProgress.duration(minutes))
                .scaledFont(14, weight: .medium, maxScale: 1.2)
                .foregroundStyle(Theme.secondary)
                .lineLimit(1).minimumScaleFactor(0.65)
        }
        .frame(width: width, height: 76)
        .background(Theme.surface, in: .rect(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(isSelected ? outline.opacity(0.85) : .clear, lineWidth: 1.25)
        }
        .shadow(color: outline.opacity(isSelected ? 0.08 : 0), radius: 4, y: 2)
        .rotationEffect(.degrees([-3, 2, -2, 3][index % 4]))
    }

    private var outline: Color { Color(hex: 0xB46759) }
}
