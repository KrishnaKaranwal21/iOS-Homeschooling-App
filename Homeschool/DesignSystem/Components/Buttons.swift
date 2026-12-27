import SwiftUI

/// Look of the main call-to-action: a full-width dark capsule with the title centred.
/// Use it as `Button("Title") { ... }.buttonStyle(.primaryHomeschool)`.
struct PrimaryButtonStyle: ButtonStyle {
    /// Solid grey look for "not ready yet". The button stays tappable.
    var isDimmed = false

    @Environment(\.uiScale) private var uiScale

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(uiScale > 1 ? .title3.weight(.semibold) : .headline)
            .frame(maxWidth: .infinity)
            .frame(minHeight: uiScale > 1 ? 62 : 56)
            .foregroundStyle(Color.white)
            .background(isDimmed ? Color(hex: 0xAEAEB2) : Theme.buttonFill, in: .capsule)
            .contentShape(.capsule)
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

/// Presses a card in slightly while it is touched, unless Reduce Motion is on.
struct CardPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primaryHomeschool: PrimaryButtonStyle { PrimaryButtonStyle() }

    static func primaryHomeschool(isDimmed: Bool) -> PrimaryButtonStyle {
        PrimaryButtonStyle(isDimmed: isDimmed)
    }
}
