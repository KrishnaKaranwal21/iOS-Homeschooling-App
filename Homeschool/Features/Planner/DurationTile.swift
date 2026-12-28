import SwiftUI

/// A tile with a number of minutes, such as a task's learning time.
struct DurationTile: View {
    let title: String
    let minutes: Int
    let detail: String
    /// An arrow for tiles that open something.
    var showsArrow = false

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).scaledFont(13, weight: .medium, maxScale: 1.2).foregroundStyle(WeekStyle.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("\(minutes)").scaledFont(31, weight: .bold, maxScale: 1.2)
                Text("min").scaledFont(15, weight: .medium, maxScale: 1.2)
                if showsArrow {
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").accessibilityHidden(true).scaledFont(12)
                }
            }
            Text(detail).scaledFont(11, maxScale: 1.2).foregroundStyle(WeekStyle.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 92, alignment: .leading)
        .background(WeekStyle.field, in: .rect(cornerRadius: 15))
    }
}
