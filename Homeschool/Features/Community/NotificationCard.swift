import SwiftUI

/// What one notification says: icon, title, detail and time, with a dot while it is new.
struct NotificationCard: View {
    let item: AppNotification

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            RoundIcon(symbol: item.symbol, size: 44).scaledFont(17, weight: .semibold, maxScale: 1.2)
            VStack(alignment: .leading, spacing: 3) {
                Group {
                    Text(item.title).rowTitle()
                    Text(item.detail).rowDetail()
                }
                .multilineTextAlignment(.leading)
                Text(item.time)
                    .scaledFont(12, maxScale: 1.3)
                    .foregroundStyle(Theme.gatherText)
                    .padding(.top, 2)
            }
            Spacer(minLength: 0)
            if item.isNew {
                Circle()
                    .fill(Theme.gatherAccent)
                    .frame(width: 10, height: 10)
                    .padding(.top, 6)
                    .accessibilityLabel("New")
            }
            // Only for a notification that opens something.
            if item.action != .none {
                Image(systemName: "chevron.right").accessibilityHidden(true)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.dotInactive)
                    .padding(.top, 6)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
