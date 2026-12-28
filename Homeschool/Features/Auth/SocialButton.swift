import SwiftUI

// MARK: - SocialButton

/// A wide white button to sign in with Apple or Google.
struct SocialButton: View {
    let provider: SocialProvider
    let isLoading: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Group {
                    if isLoading { ProgressView() } else { logo }
                }
                .frame(width: 26, height: 26)
                Text("Continue with \(provider.title)")
                    .scaledFont(17, weight: .semibold)
            }
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(Theme.surface, in: .rect(cornerRadius: 20))
            .roundedStroke(Theme.lavender.opacity(0.7), cornerRadius: 20)
            .contentShape(.rect(cornerRadius: 20))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private var logo: some View {
        switch provider {
        case .apple: Image(systemName: "apple.logo").scaledFont(22)
        case .google: GoogleLogo()
        }
    }
}

// MARK: - GoogleLogo

/// The four-colour "G", drawn with shapes.
// TODO: Use Google's own logo file before release.
private struct GoogleLogo: View {
    private let blue = Color(hex: 0x4285F4)

    var body: some View {
        ZStack {
            arc(from: 0, to: 0.125, blue)
            arc(from: 0.125, to: 0.4, Color(hex: 0x34A853))
            arc(from: 0.4, to: 0.58, Color(hex: 0xFBBC05))
            arc(from: 0.58, to: 0.875, Color(hex: 0xEA4335))
            Rectangle()
                .fill(blue)
                .frame(width: 12, height: 4.5)
                .offset(x: 6)
        }
        .frame(width: 24, height: 24)
    }

    /// A part of the ring. 0 and 1 are on the right, 0.25 is at the bottom.
    private func arc(from start: CGFloat, to end: CGFloat, _ color: Color) -> some View {
        Circle()
            .trim(from: start, to: end)
            .stroke(color, lineWidth: 4.5)
            .padding(2.25)
    }
}
