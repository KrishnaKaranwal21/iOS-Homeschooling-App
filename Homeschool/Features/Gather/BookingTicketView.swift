import SwiftUI
import UniformTypeIdentifiers

/// The ticket on the whole screen, with buttons to share it or save it as a picture.
struct BookingTicketView: View {
    let event: Event
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @State private var qrCode: Image?
    @State private var picture: TicketImage?
    @State private var showExporter = false
    @State private var showSavedNotice = false
    @State private var errorMessage: String?

    private var current: Event { state.latest(event) }
    private var registration: Registration? { current.isRegistered ? state.registrations[event.id] : nil }
    private var fileName: String { "HomeSchool-Ticket-\(registration?.code ?? "booking")" }

    var body: some View {
        ScrollView {
            if let registration {
                ticketPage(registration)
            } else {
                ContentUnavailableView("No active booking", systemImage: "ticket",
                                       description: Text("Register for this event to get your booking ticket."))
                    .padding(.top, 60)
            }
        }
        .background {
            LinearGradient(colors: [Theme.field, Theme.background, Theme.background],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        }
        .scrollBlurHeader { header }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if registration != nil { exportButtons }
        }
        .task(id: registration?.id) {
            if let registration { prepareTicket(registration) }
        }
        .fileExporter(isPresented: $showExporter, document: picture, contentType: .png, defaultFilename: fileName) { result in
            switch result {
            case .success:
                showSavedNotice = true
            case .failure(let error):
                guard (error as NSError).code != NSUserCancelledError else { return }
                errorMessage = "The ticket couldn’t be saved. Please try again."
            }
        }
        .alert("Ticket saved", isPresented: $showSavedNotice) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your ticket image is ready to use offline.")
        }
        .toolbarVisibility(.hidden, for: .navigationBar)
    }

    private func ticketPage(_ registration: Registration) -> some View {
        VStack(spacing: 28) {
            ticket(registration)
            Text("Show this ticket to the organizer at check-in.")
                .scaledFont(13, maxScale: 1.35)
                .foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
            if let errorMessage {
                Text(errorMessage).font(.subheadline).foregroundStyle(Theme.secondary)
                Button("Try again") { prepareTicket(registration) }.tint(Theme.accent)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 40)
        .padding(.bottom, 30)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
    }

    private func ticket(_ registration: Registration) -> some View {
        BookingTicketCard(event: current, registration: registration, qrCode: qrCode)
    }

    private var header: some View {
        ZStack {
            Text("Ticket")
                .scaledFont(18, weight: .bold, maxScale: 1.3)
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .scaledFont(17)
                        .foregroundStyle(Theme.ink)
                        .frame(width: 44, height: 44)
                        .gatherGlass(in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close ticket")
                Spacer()
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }

    // MARK: - Sharing and saving

    private var exportButtons: some View {
        HStack(spacing: 12) {
            ShareLink(item: picture ?? TicketImage(data: Data()), preview: SharePreview(fileName)) {
                Label("Share", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .foregroundStyle(Theme.ink)
                    .background(Theme.field, in: Capsule())
            }
            .accessibilityIdentifier("ticket.share")
            Button { showExporter = true } label: {
                Label("Download", systemImage: "arrow.down.to.line")
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .foregroundStyle(.white)
                    .background(Theme.charcoal, in: Capsule())
            }
            .accessibilityIdentifier("ticket.download")
        }
        .buttonStyle(.plain)
        .scaledFont(15, weight: .semibold, maxScale: 1.3)
        .disabled(picture == nil)
        .opacity(picture == nil ? 0.5 : 1)
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 16)
        .background(Theme.background.opacity(0.95))
    }

    /// Makes the QR code, and the picture of the whole ticket that can be shared or saved.
    private func prepareTicket(_ registration: Registration) {
        errorMessage = nil
        qrCode = BookingCode(event: current, registration: registration).qrCode().map { Image(decorative: $0, scale: 1) }
        picture = qrCode == nil ? nil : TicketImage(of: ticket(registration))
        if picture == nil { errorMessage = "The ticket couldn’t be prepared. Please try again." }
    }
}
