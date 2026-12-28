import SwiftUI

/// A small bar above the tab bar that says what just happened, with a button to undo it.
struct UndoNotice: View {
    let symbol: String
    var symbolSize: CGFloat = 19
    let title: String
    let detail: String
    var detailLineLimit: Int?
    let undoIdentifier: String
    let onUndo: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).scaledFont(symbolSize)
                .foregroundStyle(WeekStyle.purple)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).scaledFont(12, weight: .semibold, maxScale: 1.25)
                Text(detail).scaledFont(11, maxScale: 1.25).foregroundStyle(Theme.secondary)
                    .lineLimit(detailLineLimit)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            Button("Undo", action: onUndo)
                .scaledFont(14, weight: .semibold, maxScale: 1.25)
                .foregroundStyle(WeekStyle.purple).frame(minWidth: 44, minHeight: 44)
                .accessibilityIdentifier(undoIdentifier)
        }
        .padding(.horizontal, 14).padding(.vertical, 5)
        .gatherGlass(in: RoundedRectangle(cornerRadius: 20), tint: Theme.lilac.opacity(0.6))
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .accessibilityElement(children: .contain)
    }
}
