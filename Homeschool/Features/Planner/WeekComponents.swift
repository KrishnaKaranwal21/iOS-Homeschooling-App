import SwiftUI

// MARK: - ActivityRemovalNotice

struct ActivityRemovalNotice: View {
    let activity: WeekActivity
    let onUndo: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "arrow.uturn.backward.circle").scaledFont(21)
                .foregroundStyle(WeekStyle.purple)
            VStack(alignment: .leading, spacing: 2) {
                Text("Removed from \(activity.date.formatted(.dateTime.weekday(.wide)))")
                    .scaledFont(12, weight: .semibold, maxScale: 1.25)
                Text(activity.title).scaledFont(11, maxScale: 1.25)
                    .foregroundStyle(Theme.secondary).lineLimit(1)
            }
            Spacer(minLength: 4)
            Button("Undo", action: onUndo)
                .scaledFont(14, weight: .semibold, maxScale: 1.25)
                .foregroundStyle(WeekStyle.purple).frame(minWidth: 44, minHeight: 44)
                .accessibilityIdentifier("home.undoRemoval")
        }
        .padding(.horizontal, 14).padding(.vertical, 5)
        .gatherGlass(in: RoundedRectangle(cornerRadius: 20), tint: Theme.lilac.opacity(0.6))
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}

// MARK: - View extensions

extension View {
    func weekFormCard() -> some View {
        background(Theme.surface, in: .rect(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(WeekStyle.border, lineWidth: 0.8))
    }
}

// MARK: - DayOffNotice

/// Shown after "Take today off", with a way to undo it.
struct DayOffNotice: View {
    let message: String
    let onUndo: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "bed.double").scaledFont(19)
                .foregroundStyle(WeekStyle.purple)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Day off").scaledFont(12, weight: .semibold, maxScale: 1.25)
                if !message.isEmpty {
                    Text(message).scaledFont(11, maxScale: 1.25).foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 4)
            Button("Undo", action: onUndo)
                .scaledFont(14, weight: .semibold, maxScale: 1.25)
                .foregroundStyle(WeekStyle.purple).frame(minWidth: 44, minHeight: 44)
                .accessibilityIdentifier("home.undoDayOff")
        }
        .padding(.horizontal, 14).padding(.vertical, 5)
        .gatherGlass(in: RoundedRectangle(cornerRadius: 20), tint: Theme.lilac.opacity(0.6))
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .accessibilityElement(children: .contain)
    }
}
