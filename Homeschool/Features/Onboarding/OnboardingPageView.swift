import SwiftUI

/// One page of the introduction: a big title, a lavender card and a short text.
struct OnboardingPageView: View {
    let page: OnboardingPage
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.isLandscape) private var isLandscape

    var body: some View {
        if sizeClass == .regular { widePage } else { phonePage }
    }

    // MARK: - iPhone

    private var phonePage: some View {
        VStack(alignment: .leading, spacing: 0) {
            title(size: 40, tracking: -1.6, maxScale: 1.3)
                .padding(.horizontal, 26)
                .padding(.top, 28)
            card
                .frame(height: 300)
                .background(Theme.lavender, in: .rect(cornerRadius: 40))
                .padding(.horizontal, 24)
                .padding(.top, 20)
            texts(size: 16, noteSize: 14, alignment: .leading)
                .padding(.horizontal, 30)
                .padding(.top, 36)
            Spacer(minLength: 0)
        }
    }

    // MARK: - iPad

    /// In the middle of the screen, with a larger card.
    private var widePage: some View {
        Group {
            if isLandscape {
                HStack(spacing: 72) {
                    VStack(alignment: .leading, spacing: 20) {
                        wideTitle
                        wideTexts
                    }
                    .frame(maxWidth: 460, alignment: .leading)
                    wideCard
                }
            } else {
                VStack(spacing: 36) {
                    wideTitle
                    wideCard
                    wideTexts
                }
            }
        }
        .padding(.horizontal, 40)
        .frame(maxWidth: .infinity)
    }

    private var wideTitle: some View {
        title(size: 46, tracking: -1.8, maxScale: 1.2)
            .multilineTextAlignment(isLandscape ? .leading : .center)
    }

    private var wideTexts: some View {
        texts(size: 18, noteSize: 15)
            .multilineTextAlignment(isLandscape ? .leading : .center)
            .frame(maxWidth: 520)
    }

    /// The card of the phone, scaled up so that nothing inside it gets lost.
    private var wideCard: some View {
        card
            .frame(width: 345, height: 300)
            .scaleEffect(1.32)
            .frame(width: 456, height: 396)
            .background(Theme.lavender)
            .clipShape(.rect(cornerRadius: 48))
    }

    // MARK: - Parts of both

    @ViewBuilder private var card: some View {
        switch page {
        case .roadmap: RoadmapCard()
        case .community: CommunityCard()
        case .inspiration: InspirationCard()
        }
    }

    private func title(size: CGFloat, tracking: CGFloat, maxScale: CGFloat) -> some View {
        Text(page.title)
            .scaledFont(size, weight: .bold, maxScale: maxScale)
            .tracking(tracking)
            .lineSpacing(-6)
            .foregroundStyle(Theme.ink)
    }

    private func texts(size: CGFloat, noteSize: CGFloat, alignment: HorizontalAlignment = .center) -> some View {
        VStack(alignment: alignment, spacing: 12) {
            Text(page.subtitle).scaledFont(size, maxScale: 1.3)
            if let note = page.privacyNote {
                HStack(spacing: 10) {
                    Image(systemName: "lock").scaledFont(noteSize - 1, maxScale: 1.3)
                    Text(note).scaledFont(noteSize, maxScale: 1.3)
                }
            }
        }
        .foregroundStyle(Theme.muted)
    }
}
