import Foundation
import CryptoKit
import CoreImage.CIFilterBuiltins

/// What the QR code on a ticket says: which event and which booking, without names or contact details.
/// A check-in service must compare it with its own list of bookings before it lets someone in.
struct BookingCode: Encodable {
    let type = "homeschool.booking"
    let version = 1
    let event: String
    let booking: UUID
    let reference: String

    init(event: Event, registration: Registration) {
        self.event = SHA256.hash(data: Data(event.storageKey.utf8)).hexText
        booking = registration.id
        reference = registration.code
    }

    /// Draws the QR code.
    func qrCode() -> CGImage? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let message = try? encoder.encode(self) else { return nil }

        let filter = CIFilter.qrCodeGenerator()
        filter.message = message
        filter.correctionLevel = "Q"
        guard let code = filter.outputImage else { return nil }
        // Scanners need a white border around the code, and squares with sharp edges.
        let border = CIImage(color: .white).cropped(to: code.extent.insetBy(dx: -4, dy: -4))
        let picture = code.composited(over: border).transformed(by: CGAffineTransform(scaleX: 12, y: 12))
        return CIContext().createCGImage(picture, from: picture.extent)
    }
}
