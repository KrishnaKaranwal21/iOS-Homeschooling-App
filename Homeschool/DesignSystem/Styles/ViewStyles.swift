import SwiftUI

extension View {
    /// White card with a hairline border and rounded corners.
    func insetCard() -> some View {
        background(Theme.surface, in: .rect(cornerRadius: Theme.insetRadius))
            .roundedStroke(Theme.cardBorder, cornerRadius: Theme.insetRadius)
    }

    /// A filled card with round corners and a thin line just inside its edge.
    func borderedCard(_ fill: Color = Theme.surface, cornerRadius: CGFloat = 24, border: Color = Theme.cardBorder,
                      lineWidth: CGFloat = 1) -> some View {
        background(fill, in: .rect(cornerRadius: cornerRadius))
            .overlay(RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(border, lineWidth: lineWidth))
    }

    /// White card with a thin lilac line around it, used on the Profile and Gather pages.
    func lilacCard(_ fill: Color = Theme.surface, cornerRadius: CGFloat = 26) -> some View {
        background(fill, in: .rect(cornerRadius: cornerRadius))
            .roundedStroke(Theme.lilacBorder, cornerRadius: cornerRadius)
    }

    /// White rounded box with a hairline border, used for form fields on the Gather screens.
    func gatherField(minHeight: CGFloat = 52) -> some View {
        padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .leading)
            .background(Theme.surface, in: .rect(cornerRadius: 16))
            .roundedStroke(Theme.cardBorder, cornerRadius: 16)
    }

    /// The bar with the main button that floats at the bottom of an event page.
    func floatingBar() -> some View {
        padding(6)
            .background(.regularMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(Theme.ink.opacity(0.12), lineWidth: 1))
    }

    /// White sheet with large round corners at the top, which fades out at the bottom of the page.
    func fadingSheet() -> some View {
        background {
            UnevenRoundedRectangle(topLeadingRadius: 38, topTrailingRadius: 38)
                .fill(Theme.surface)
                .mask {
                    VStack(spacing: 0) {
                        Color.black
                        LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 72)
                    }
                }
        }
    }

    /// The look of a full-height sheet: a grab bar and round corners.
    func largeSheet() -> some View {
        presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(28)
    }

    /// Draws a rounded border on top of the view. Pass `Color.clear` to hide it without moving anything.
    func roundedStroke<S: ShapeStyle>(_ style: S, cornerRadius: CGFloat, lineWidth: CGFloat = 1) -> some View {
        overlay {
            RoundedRectangle(cornerRadius: cornerRadius)
                .stroke(style, lineWidth: lineWidth)
        }
    }

    /// An alert with an OK button, shown while `message` has text. Closing it clears the message.
    func messageAlert(_ title: String, message: Binding<String?>) -> some View {
        let isShown = Binding(get: { message.wrappedValue != nil },
                              set: { if !$0 { message.wrappedValue = nil } })
        return alert(title, isPresented: isShown) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message.wrappedValue ?? "")
        }
    }

    /// Liquid Glass on iOS 26 and newer, a frosted material on older versions.
    @ViewBuilder
    func gatherGlass<S: Shape>(in shape: S, tint: Color? = nil) -> some View {
        if #available(iOS 26, *) {
            glassEffect(.regular.tint(tint).interactive(), in: shape)
        } else {
            background { shape.fill(tint?.opacity(0.35) ?? Color.clear) }
                .background(.ultraThinMaterial, in: shape)
        }
    }
}

/// Apple's own switch (with its Liquid Glass look on iOS 26 and newer) in the app's purple.
struct HomeschoolSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Toggle(isOn: configuration.$isOn) { configuration.label }
            .toggleStyle(.switch)
            .tint(Theme.tabSelected)
    }
}
