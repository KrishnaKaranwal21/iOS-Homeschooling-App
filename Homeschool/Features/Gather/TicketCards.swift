import SwiftUI
import UniformTypeIdentifiers

// MARK: - BookingTicketCard

/// The ticket body of `BookingTicketView`: event details, booking reference and QR code.
struct BookingTicketCard: View {
    let event: Event
    let registration: Registration
    let qrImage: Image?

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Group {
                if let qrImage {
                    qrImage.interpolation(.none).resizable().scaledToFit()
                        .accessibilityLabel("Booking QR code. Reference \(registration.code)")
                } else {
                    ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                        .accessibilityLabel("Preparing booking QR code")
                }
            }
            .frame(maxWidth: 184).aspectRatio(1, contentMode: .fit).padding(8).background(.white, in: .rect(cornerRadius: 10))
            .frame(maxWidth: .infinity).padding(.top, 40).padding(.bottom, 8)

            DashedLine(vertical: false).stroke(Theme.secondary.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [2, 4]))
                .frame(height: 1).padding(.vertical, 4)
            VStack(alignment: .leading, spacing: 7) {
                Text(event.title).scaledFont(19, weight: .bold, maxScale: 1.35).foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(event.mode == .online ? "Online event" : event.locationLines.title)
                    .scaledFont(14, maxScale: 1.35).foregroundStyle(Theme.secondary)
            }
            VStack(spacing: 12) {
                detail("Name", registration.registrant.parentName)
                detail("Group", event.host)
                detail("Date", event.start.formatted(.dateTime.day().month(.abbreviated).year()))
                detail("Time", event.timeWithZone)
                detail(registration.places == 1 ? "Learner" : "Learners", registration.registrant.childName)
                if registration.places > 1 { detail("Places", String(registration.places)) }
                detail("Booking", registration.code)
            }
            .padding(.top, 3)
        }
        .padding(.horizontal, 22).padding(.bottom, 30)
        .background(Theme.surface, in: TicketNotchShape())
        .overlay { TicketNotchShape().stroke(Theme.cardBorder.opacity(0.35), lineWidth: 0.5) }
        .accessibilityIdentifier("ticket.booking")
    }

    private func detail(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Text(label).foregroundStyle(Theme.secondary).frame(width: 65, alignment: .leading)
            Text(value.isEmpty ? "—" : value).foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, alignment: .trailing).multilineTextAlignment(.trailing)
        }
        .scaledFont(13, maxScale: 1.35).fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - TicketNotchShape

/// A rounded rectangle with a semicircular notch cut into the top edge, like a torn ticket.
struct TicketNotchShape: Shape {
    func path(in rect: CGRect) -> Path {
        let radius: CGFloat = 20
        let notch: CGFloat = 32
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + radius, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX - notch, y: rect.minY))
        path.addArc(center: CGPoint(x: rect.midX, y: rect.minY), radius: notch, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: true)
        path.addLine(to: CGPoint(x: rect.maxX - radius, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + radius), control: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - radius))
        path.addQuadCurve(to: CGPoint(x: rect.maxX - radius, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + radius, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - radius), control: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
        path.addQuadCurve(to: CGPoint(x: rect.minX + radius, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        path.closeSubpath()
        return path
    }
}
