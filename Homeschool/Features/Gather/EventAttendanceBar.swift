import SwiftUI

/// The bar at the bottom of an event page: the price and "Register", or "Going" once the family has a place.
/// The host sees "Questions" instead.
struct EventAttendanceBar: View {
    let event: Event
    let onShowQuestions: () -> Void
    @State private var showConfirmation = false

    var body: some View {
        HStack(spacing: 16) {
            Text(event.isHostedByMe ? "Hosting" : event.priceText)
                .scaledFont(17, weight: .semibold, maxScale: 1.2)
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.leading, 18)
            Spacer(minLength: 0)
            button.buttonStyle(AttendButtonStyle())
        }
        .floatingBar()
        .shadow(color: .black.opacity(0.12), radius: 16, y: 5)
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .fullScreenCover(isPresented: $showConfirmation) { GatherConfirmationSheet(event: event) }
    }

    @ViewBuilder private var button: some View {
        if event.isHostedByMe {
            Button("Questions", action: onShowQuestions)
        } else if event.isRegistered {
            Button { showConfirmation = true } label: { Label("Going", systemImage: "checkmark") }
        } else {
            NavigationLink("Register") {
                RegistrationView(event: event).toolbarVisibility(.visible, for: .navigationBar)
            }
        }
    }
}

private struct AttendButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaledFont(17, weight: .semibold, maxScale: 1.25)
            .foregroundStyle(.white)
            .frame(minWidth: 100, minHeight: 46)
            .padding(.horizontal, 16)
            .background(LinearGradient(colors: [Color(hex: 0x2A2A2D), Theme.buttonFill],
                                       startPoint: .top, endPoint: .bottom), in: Capsule())
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}
