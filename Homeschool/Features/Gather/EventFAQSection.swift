import SwiftUI

/// Common questions with their answers, and a way to ask the host something else. It starts closed.
struct EventFAQSection: View {
    let event: Event
    let onAskHost: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: isExpanded ? 10 : 0) {
            heading
            if isExpanded {
                VStack(spacing: 0) {
                    faqs
                    if !event.isHostedByMe {
                        CardDivider()
                        askHostButton
                    }
                }
                .padding(.horizontal, 16)
                .lilacCard(cornerRadius: 24)
                .transition(.opacity)
            }
        }
    }

    private var heading: some View {
        Button {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { isExpanded.toggle() }
        } label: {
            HStack {
                Text(event.isHostedByMe ? "FAQs families see" : "FAQs").sectionTitle()
                Spacer()
                Image(systemName: "chevron.down").accessibilityHidden(true)
                    .scaledFont(14, weight: .semibold)
                    .foregroundStyle(Theme.secondary)
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
            }
            .frame(minHeight: 48)
            .padding(.horizontal, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
        .accessibilityHint("Show or hide the event questions")
        .accessibilityIdentifier("event.faqToggle")
    }

    @ViewBuilder private var faqs: some View {
        let faqs = event.allFAQs
        ForEach(faqs) { faq in
            if faq.id != faqs.first?.id { CardDivider() }
            DisclosureGroup {
                Text(faq.answer)
                    .rowDetail()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.bottom, 12)
            } label: {
                Text(faq.question)
                    .rowTitle()
                    .multilineTextAlignment(.leading)
                    .padding(.vertical, 12)
            }
            .tint(Theme.secondary)
        }
    }

    private var askHostButton: some View {
        Button(action: onAskHost) {
            HStack(spacing: 10) {
                Image(systemName: "bubble.left.and.text.bubble.right")
                    .foregroundStyle(Theme.accent)
                Text("Ask the host a question").rowTitle()
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").accessibilityHidden(true)
                    .scaledFont(12, weight: .semibold)
                    .foregroundStyle(Theme.secondary)
            }
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("event.askHost")
    }
}
