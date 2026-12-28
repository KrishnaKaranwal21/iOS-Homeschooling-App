import SwiftUI

/// The introduction for new families: three pages to swipe through, with buttons to go on or to skip them.
struct OnboardingView: View {
    var onFinish: () -> Void = {}

    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var scrolledPage: OnboardingPage? = .roadmap

    private var isWide: Bool { sizeClass == .regular }
    private var currentPage: OnboardingPage { scrolledPage ?? .roadmap }
    private var nextPage: OnboardingPage? {
        switch currentPage {
        case .roadmap: .community
        case .community: .inspiration
        case .inspiration: nil
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            Button("Skip", action: onFinish)
                .scaledFont(17)
                .foregroundStyle(Theme.muted)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.horizontal, 32)
                .padding(.top, 8)
                .padding(.bottom, 10)
            pages
            pageDots
                .padding(.top, 8)
                .padding(.bottom, 28)
            nextButton
                .frame(maxWidth: isWide ? 400 : .infinity)
                .padding(.horizontal, 24)
                .padding(.bottom, isWide ? 28 : 16)
        }
        .background(Theme.background.ignoresSafeArea())
    }

    /// Every page is as wide as the screen. The pages take all the height between "Skip" and the dots.
    private var pages: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 0) {
                ForEach(OnboardingPage.allCases, id: \.self) { page in
                    OnboardingPageView(page: page)
                        .containerRelativeFrame(.horizontal)
                        .frame(maxHeight: .infinity, alignment: isWide ? .center : .top)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .scrollPosition(id: $scrolledPage)
        .frame(maxHeight: .infinity)
    }

    /// In the middle on iPad. On iPhone the dots are on the left, as designed.
    private var pageDots: some View {
        HStack(spacing: 6) {
            ForEach(OnboardingPage.allCases, id: \.self) { page in
                Capsule()
                    .fill(page == currentPage ? Theme.ink : Theme.dotInactive)
                    .frame(width: page == currentPage ? 22 : 7, height: 7)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: currentPage)
        .frame(maxWidth: .infinity, alignment: isWide ? .center : .leading)
        .padding(.horizontal, 28)
    }

    private var nextButton: some View {
        Button(nextPage == nil ? "Get started" : "Next") {
            if let nextPage {
                withAnimation(.easeInOut) { scrolledPage = nextPage }
            } else {
                onFinish()
            }
        }
        .buttonStyle(.primaryHomeschool)
    }
}

#Preview {
    OnboardingView()
}
