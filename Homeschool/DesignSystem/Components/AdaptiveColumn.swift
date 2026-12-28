import SwiftUI

/// On a wide screen (iPad, or a large iPhone turned sideways) the app stays in a centred column,
/// so cards and text keep a comfortable width instead of stretching across the whole display.
/// On a compact width nothing changes.
struct AdaptiveColumn: ViewModifier {
    @Environment(\.horizontalSizeClass) private var sizeClass
    let maxWidth: CGFloat

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: sizeClass == .regular ? maxWidth : .infinity)
            .frame(maxWidth: .infinity)
            .background(Theme.background.ignoresSafeArea())
    }
}

extension View {
    func adaptiveColumn(maxWidth: CGFloat = 880) -> some View {
        modifier(AdaptiveColumn(maxWidth: maxWidth))
    }
}
