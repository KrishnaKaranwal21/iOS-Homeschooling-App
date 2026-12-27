import SwiftUI

// MARK: - RegistrationField

/// A label with a field under it.
struct RegistrationField<Content: View>: View {
    private let label: String
    private let content: Content

    init(_ label: String, @ViewBuilder content: () -> Content) {
        self.label = label
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .scaledFont(15, maxScale: 1.3)
            content
                .scaledFont(17, maxScale: 1.3)
                .gatherField()
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - RegistrationCheckbox

/// Something the parent has to agree to.
struct RegistrationCheckbox: View {
    private let text: String
    @Binding private var isOn: Bool

    init(_ text: String, isOn: Binding<Bool>) {
        self.text = text
        _isOn = isOn
    }

    var body: some View {
        Button { isOn.toggle() } label: {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: "checkmark")
                    .scaledFont(15, weight: .bold)
                    .opacity(isOn ? 1 : 0)
                    .frame(width: 30, height: 30)
                    .background(isOn ? Theme.lavender : Theme.surface, in: .rect(cornerRadius: 9))
                    .roundedStroke(isOn ? Color.clear : Theme.lilacBorder, cornerRadius: 9, lineWidth: 1.5)
                Text(text)
                    .scaledFont(15, maxScale: 1.3)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(Theme.ink)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isOn)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
    }
}

// MARK: - RegistrationNotice

/// A grey box with something the parent should know before they register.
struct RegistrationNotice: View {
    private let text: String
    private let symbol: String
    private let tint: Color

    init(_ text: String, symbol: String, tint: Color = Theme.gatherAccent) {
        self.text = text
        self.symbol = symbol
        self.tint = tint
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol).foregroundStyle(tint)
            Text(text)
                .scaledFont(15, weight: .medium, maxScale: 1.3)
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .background(Theme.chipFill, in: .rect(cornerRadius: 18))
    }
}

// MARK: - RegistrationChildLabel

/// A child's initial, name and age.
struct RegistrationChildLabel: View {
    let child: Child

    var body: some View {
        HStack(spacing: 12) {
            Text(child.name.firstLetter)
                .scaledFont(15, weight: .bold, maxScale: 1.2)
                .foregroundStyle(Theme.ink)
                .frame(width: 32, height: 32)
                .background(Circle().fill(Theme.lavender))
            VStack(alignment: .leading, spacing: 0) {
                Text(child.name).lineLimit(1)
                if let age = child.age {
                    Text("Age \(age)")
                        .scaledFont(13, maxScale: 1.3)
                        .foregroundStyle(Theme.gatherText)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
    }
}

// MARK: - RegistrationChildRow

/// A child who can be added to the registration.
struct RegistrationChildRow: View {
    let child: Child
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                RegistrationChildLabel(child: child)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Theme.gatherAccent : Theme.gatherText)
            }
            .scaledFont(17, maxScale: 1.3)
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(isSelected ? Theme.lilac : Theme.surface, in: .rect(cornerRadius: 16))
            .roundedStroke(isSelected ? Theme.gatherAccent : Theme.cardBorder, cornerRadius: 16,
                           lineWidth: isSelected ? 1.5 : 1)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isSelected)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}
