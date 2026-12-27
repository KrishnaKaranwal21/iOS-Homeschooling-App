import SwiftUI

/// A red line that says what went wrong while signing in.
struct AuthErrorText: View {
    private let message: String

    init(_ message: String) { self.message = message }

    var body: some View {
        Label(message, systemImage: "exclamationmark.circle.fill")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color.red)
    }
}
