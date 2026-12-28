import SwiftUI

/// An icon, a title and a line of help, for a page that has nothing to show yet.
struct EmptyMessage: View {
    let symbol: String
    let title: String
    let text: String
    var textColor = Theme.secondary

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .scaledFont(36)
                .foregroundStyle(Theme.tabIconInactive)
            Text(title)
                .scaledFont(18, weight: .bold, maxScale: 1.2)
                .foregroundStyle(Theme.ink)
            Text(text)
                .scaledFont(15, maxScale: 1.3)
                .foregroundStyle(textColor)
                .multilineTextAlignment(.center)
        }
    }
}
