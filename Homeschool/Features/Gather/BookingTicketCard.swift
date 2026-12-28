import SwiftUI

/// The ticket itself: the QR code, the event and who is coming. It is shown on a page and saved as a picture.
struct BookingTicketCard: View {
    let event: Event
    let registration: Registration
    let qrCode: Image?

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            qrCodeBox
                .frame(maxWidth: .infinity)
                .padding(.top, 40)
                .padding(.bottom, 8)
            DashedLine(vertical: false)
                .stroke(Theme.secondary.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [2, 4]))
                .frame(height: 1)
                .padding(.vertical, 4)
            VStack(alignment: .leading, spacing: 7) {
                Text(event.title)
                    .scaledFont(19, weight: .bold, maxScale: 1.35)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(event.mode == .online ? "Online event" : event.locationLines.title)
                    .scaledFont(14, maxScale: 1.35)
                    .foregroundStyle(Theme.secondary)
            }
            VStack(spacing: 12) {
                row("Name", registration.registrant.parentName)
                row("Group", event.host)
                row("Date", event.start.formatted(.dateTime.day().month(.abbreviated).year()))
                row("Time", event.timeWithZone)
                row(registration.places == 1 ? "Learner" : "Learners", registration.registrant.childName)
                if registration.places > 1 { row("Places", String(registration.places)) }
                row("Booking", registration.code)
            }
            .padding(.top, 3)
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 30)
        .background(Theme.surface, in: TicketShape())
        .overlay { TicketShape().stroke(Theme.cardBorder.opacity(0.35), lineWidth: 0.5) }
        .accessibilityIdentifier("ticket.booking")
    }

    private var qrCodeBox: some View {
        Group {
            if let qrCode {
                // No smoothing, so that the squares stay sharp and easy to scan.
                qrCode.interpolation(.none).resizable().scaledToFit()
                    .accessibilityLabel("Booking QR code. Reference \(registration.code)")
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .accessibilityLabel("Preparing booking QR code")
            }
        }
        .frame(maxWidth: 184)
        .aspectRatio(1, contentMode: .fit)
        .padding(8)
        .background(.white, in: .rect(cornerRadius: 10))
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Text(label)
                .foregroundStyle(Theme.secondary)
                .frame(width: 65, alignment: .leading)
            Text(value.isEmpty ? "—" : value)
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .scaledFont(13, maxScale: 1.35)
        .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - TicketShape

/// A rounded rectangle with a half circle cut out of the top, like a real ticket.
private struct TicketShape: Shape {
    func path(in rect: CGRect) -> Path {
        let radius: CGFloat = 20
        let notch: CGFloat = 32
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + radius, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX - notch, y: rect.minY))
        path.addArc(center: CGPoint(x: rect.midX, y: rect.minY), radius: notch,
                    startAngle: .degrees(180), endAngle: .degrees(0), clockwise: true)
        path.addLine(to: CGPoint(x: rect.maxX - radius, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + radius),
                          control: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - radius))
        path.addQuadCurve(to: CGPoint(x: rect.maxX - radius, y: rect.maxY),
                          control: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + radius, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - radius),
                          control: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
        path.addQuadCurve(to: CGPoint(x: rect.minX + radius, y: rect.minY),
                          control: CGPoint(x: rect.minX, y: rect.minY))
        path.closeSubpath()
        return path
    }
}
