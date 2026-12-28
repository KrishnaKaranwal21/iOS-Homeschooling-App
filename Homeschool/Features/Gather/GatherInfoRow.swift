import SwiftUI

/// One grey line on the card of an event, such as the date with a calendar in front of it.
struct GatherInfoRow: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .frame(width: 18)
            Text(text)
                .lineLimit(1)
        }
        .scaledFont(14, maxScale: 1.3)
        .foregroundStyle(Theme.gatherText)
    }
}
