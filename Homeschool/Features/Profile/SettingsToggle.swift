import SwiftUI

/// One switch on a settings page: icon, title, and a line that says what it does.
struct SettingsToggle: View {
    let title: String
    var detail: String?
    let symbol: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 12) {
            IconTile(symbol: symbol)
            Toggle(isOn: $isOn) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .scaledFont(16, maxScale: 1.25)
                        .foregroundStyle(Theme.ink)
                    if let detail {
                        Text(detail)
                            .scaledFont(13, maxScale: 1.3)
                            .foregroundStyle(Theme.gatherText)
                    }
                }
            }
            .tint(Theme.tabSelected)
        }
    }
}
