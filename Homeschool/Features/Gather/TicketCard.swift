import SwiftUI

/// A booked event drawn as a ticket: the date, the title and the place, and a button that opens the real ticket.
struct TicketCard: View {
    let event: Event
    let onOpenTicket: () -> Void

    private let dateWidth: CGFloat = 114
    private let topHeight: CGFloat = 128

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 0) {
                dateTile
                    .frame(width: dateWidth, height: topHeight)
                details
                    .padding(.top, 20)
                    .padding(.leading, 20)
                    .padding(.trailing, 16)
                Spacer(minLength: 0)
            }
            .frame(height: topHeight)
            .overlay(alignment: .leading) {
                dashes(vertical: true)
                    .frame(width: 1)
                    .padding(.leading, dateWidth)
                    .padding(.top, 14)
            }
            dashes(vertical: false)
                .frame(height: 1)
            bottomRow
                .padding(.horizontal, 20)
                .frame(maxHeight: .infinity)
        }
        .frame(height: 176)
        .background(Theme.pink)
        .clipShape(.rect(cornerRadius: 28))
    }

    private func dashes(vertical: Bool) -> some View {
        DashedLine(vertical: vertical)
            .stroke(Theme.ink.opacity(0.22), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
    }

    private var dateTile: some View {
        VStack(spacing: 2) {
            Text(event.month)
                .scaledFont(13, weight: .bold, maxScale: 1.2)
                .foregroundStyle(Theme.warmText)
            Capsule().fill(Theme.pink).frame(width: 20, height: 4)
            Text(event.day.formatted(.number.precision(.integerLength(2...))))
                .scaledFont(36, weight: .heavy, maxScale: 1.2)
                .foregroundStyle(Theme.ink)
            Text(event.weekday)
                .scaledFont(12, maxScale: 1.2)
                .foregroundStyle(Theme.gatherText)
        }
        .frame(width: 72, height: 86)
        .background(Theme.surface, in: .rect(cornerRadius: 18))
        .shadow(color: .black.opacity(0.08), radius: 6, y: 3)
        .rotationEffect(.degrees(-6))
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(event.title)
                .scaledFont(24, weight: .heavy, maxScale: 1.2)
                .tracking(-0.6)
                .foregroundStyle(Theme.ink)
                .lineLimit(2)
                .minimumScaleFactor(0.75)

            HStack(spacing: 6) {
                Image(systemName: "clock.fill")
                Text(event.time)
                Rectangle()
                    .fill(Theme.ink.opacity(0.35))
                    .frame(width: 1, height: 14)
                    .padding(.horizontal, 2)
                Image(systemName: "mappin.circle.fill")
                Text(event.locality).lineLimit(1)
            }
            .scaledFont(14, maxScale: 1.2)
            .foregroundStyle(Theme.warmText)

            Text("By \(event.host)")
                .scaledFont(14, maxScale: 1.2)
                .foregroundStyle(Theme.secondary)
                .lineLimit(1)
        }
    }

    private var bottomRow: some View {
        HStack {
            Text("Your place is saved")
                .scaledFont(15, maxScale: 1.3)
                .foregroundStyle(Theme.secondary)
            Spacer(minLength: 8)
            Button(action: onOpenTicket) {
                Text("View ticket")
                    .scaledFont(15, weight: .semibold, maxScale: 1.3)
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .gatherGlass(in: Capsule())
            }
            .buttonStyle(.plain)
        }
    }
}
