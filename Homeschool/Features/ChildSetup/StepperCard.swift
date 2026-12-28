import SwiftUI

/// A large number with minus and plus buttons under it.
struct StepperCard: View {
    let title: String
    let unit: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).cardTitle()
            Text("\(value)").scaledFont(56, weight: .bold)
            Text(unit).font(.footnote).foregroundStyle(Theme.systemGray)
            HStack(spacing: 0) {
                button("minus", label: "Decrease", isEnabled: value > range.lowerBound) { value -= 1 }
                Rectangle().fill(Theme.cardBorder).frame(width: 1, height: 24)
                button("plus", label: "Increase", isEnabled: value < range.upperBound) { value += 1 }
            }
            .frame(minHeight: 52)
            .background(Capsule().fill(Theme.surface))
            .padding(.top, 8)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(color, in: .rect(cornerRadius: Theme.insetRadius))
    }

    private func button(_ symbol: String, label: String, isEnabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .scaledFont(20)
                .foregroundStyle(isEnabled ? Theme.obsidian : Theme.checkBorder)
                .frame(maxWidth: .infinity, minHeight: 52)
        }
        .disabled(!isEnabled)
        .accessibilityLabel("\(label) \(title)")
    }
}
