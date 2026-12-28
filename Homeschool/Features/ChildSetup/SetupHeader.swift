import SwiftUI

/// The title and subtitle at the top of a child-setup page.
struct SetupHeader: View {
    let title: String
    var subtitle: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.largeTitle.bold())
                .foregroundStyle(Theme.obsidian)
            if let subtitle {
                Text(subtitle)
                    .foregroundStyle(Theme.systemGray)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
