import SwiftUI

/// What the host wrote about the event, and its category. A long text starts with six lines and "Read more".
struct EventDescription: View {
    let event: Event
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isExpanded = false
    @State private var fullHeight: CGFloat = 0
    @State private var shortHeight: CGFloat = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            text
                .lineLimit(isExpanded ? nil : 6)
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                    if !isExpanded { shortHeight = $0 }
                }
                .background(alignment: .topLeading) { hiddenFullText }
            if isExpanded || fullHeight > shortHeight + 1 {
                Button(isExpanded ? "Read less" : "Read more") {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { isExpanded.toggle() }
                }
                .buttonStyle(.plain)
                .scaledFont(16, weight: .semibold, maxScale: 1.3)
                .foregroundStyle(Theme.accent)
                .accessibilityIdentifier("event.readMore")
            }
            Text(event.normalizedCategory)
                .scaledFont(13, weight: .semibold, maxScale: 1.25)
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .roundedStroke(Theme.cardBorder, cornerRadius: 18)
        }
    }

    /// The host can use markdown, such as **bold**.
    private var text: some View {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        let about = (try? AttributedString(markdown: event.about, options: options)) ?? AttributedString(event.about)
        return Text(about)
            .scaledFont(16, maxScale: 1.35)
            .foregroundStyle(Theme.secondary)
            .lineSpacing(5)
    }

    /// The whole text, only to measure whether it needs more than six lines.
    private var hiddenFullText: some View {
        text
            .fixedSize(horizontal: false, vertical: true)
            .hidden()
            .accessibilityHidden(true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { fullHeight = $0 }
    }
}
