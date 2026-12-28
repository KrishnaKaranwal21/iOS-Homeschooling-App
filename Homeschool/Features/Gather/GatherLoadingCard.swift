import SwiftUI

/// Grey shapes where the next event cards will be, with a light that moves across them.
struct GatherLoadingCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isShimmering = false

    var body: some View {
        shapes
            .foregroundStyle(Theme.loadingFill)
            .overlay {
                if !reduceMotion { shimmer.mask { shapes } }
            }
            .padding(12)
            .lilacCard(cornerRadius: 28)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.linear(duration: 1.2).repeatForever(autoreverses: false)) { isShimmering = true }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Loading more events")
            .accessibilityIdentifier("gather.loading")
    }

    /// The cover, the lines of text and the people going, in the same places as on a real card.
    private var shapes: some View {
        VStack(alignment: .leading, spacing: 9) {
            RoundedRectangle(cornerRadius: 18)
                .aspectRatio(1.87, contentMode: .fit)
                .padding(.bottom, 6)
            Capsule().frame(height: 16).padding(.trailing, 65)
            Capsule().frame(width: 185, height: 13)
            Capsule().frame(width: 164, height: 10)
            Capsule().frame(width: 145, height: 10)
            HStack(spacing: -3) {
                ForEach(0..<3) { _ in Circle().frame(width: 25, height: 25) }
                Capsule().frame(width: 53, height: 9).padding(.leading, 16)
            }
            .padding(.top, 9)
        }
    }

    private var shimmer: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            LinearGradient(colors: [.clear, Theme.ink.opacity(0.055), .clear], startPoint: .leading, endPoint: .trailing)
                .frame(width: width * 0.6)
                .offset(x: isShimmering ? width : -width * 0.6)
        }
    }
}
