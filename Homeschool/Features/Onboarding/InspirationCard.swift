import SwiftUI

/// The card on the third page of the introduction, about events for families.
struct InspirationCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("A LITTLE INSPIRATION")
                .scaledFont(12, weight: .medium, maxScale: 1.15)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Theme.blush, in: .rect(cornerRadius: 8))
            Text("Saturday,\noutside.")
                .scaledFont(40, weight: .bold, maxScale: 1.15)
                .tracking(-1.4)
                .lineSpacing(-6)
                .padding(.top, 14)
            Text("Nature walks. Making things.\nLearning with other families.")
                .scaledFont(16, maxScale: 1.15)
                .padding(.top, 10)

            Spacer(minLength: 12)

            Rectangle()
                .fill(Theme.ink.opacity(0.5))
                .frame(height: 1)
            HStack {
                Text("DISCOVER  /  JOIN  /  HOST")
                    .scaledFont(13, weight: .medium, maxScale: 1.15)
                Spacer()
                Image(systemName: "arrow.up.right")
                    .scaledFont(18, maxScale: 1.15)
            }
            .padding(.top, 14)
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 26)
        .padding(.top, 24)
        .padding(.bottom, 22)
    }
}
