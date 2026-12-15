import SwiftUI
import LocalAuthentication

struct LoginView: View {

    /// Called after signing in. `true` when the account already existed.
    var onSuccess: (_ returning: Bool) -> Void = { _ in }

    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.isLandscape) private var isLandscape

    @State private var email = ""
    @State private var unlocking = false
    @State private var unlockError: String?
    @State private var attempted = false
    @FocusState private var emailFocused: Bool

    private var cleanEmail: String { email.trimmingCharacters(in: .whitespaces) }
    private var emailIsValid: Bool { AuthValidation.isValidEmail(cleanEmail) }
    private var emailError: String? {
        guard attempted, !emailIsValid else { return nil }
        return cleanEmail.isEmpty ? "Enter your email" : "Enter a valid email address"
    }

    // MARK: Body

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            entry

        }
        .foregroundStyle(Theme.ink)
    }

    /// Height of everything on this screen except the illustration (titles, buttons, email block).
    private let fixedContentHeight: CGFloat = 365

    private var entry: some View {
        Group {
            if sizeClass == .regular { wideEntry } else { entryContent }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onSubmit(openProfile)
    }

    // MARK: iPad: a centred sign-in card

    private var wideEntry: some View {
        let content = Group {
            if isLandscape {
                HStack(spacing: 64) {
                    wideHero.frame(maxWidth: 420)
                    wideForm
                }
            } else {
                VStack(spacing: 36) {
                    wideHero
                    wideForm
                }
            }
        }
        .padding(40)
        .frame(maxWidth: .infinity)

        // Centred when it fits. Scrolls when the keyboard takes the room.
        return ViewThatFits(in: .vertical) {
            content.frame(maxHeight: .infinity)
            ScrollView { content }
                .scrollDismissesKeyboard(.interactively)
        }
    }

    private var wideHero: some View {
        VStack(spacing: 12) {
            Image("LoginIllustration")
                .resizable()
                .scaledToFit()
                .frame(maxHeight: isLandscape ? 360 : 280)
                .accessibilityHidden(true)
            Text("Come on in.")
                .scaledFont(46, weight: .bold)
                .tracking(-1.8)
                .foregroundStyle(Theme.ink)
            Text("Your family’s learning starts here.")
                .scaledFont(18)
                .foregroundStyle(Theme.muted)
        }
        .multilineTextAlignment(.center)
    }

    private var wideForm: some View {
        VStack(spacing: 18) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Email address")
                    .scaledFont(16)
                    .foregroundStyle(Theme.muted)

                AuthField(icon: "envelope", error: emailError) {
                    TextField("you@example.com", text: $email)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.send)
                        .focused($emailFocused)
                }

                if emailError == nil {
                    Text("Your email identifies your local family profile.")
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)
                        .padding(.horizontal, 4)
                }
            }

            sendSection
        }
        .padding(32)
        .frame(maxWidth: 500)
        .background(Theme.surface, in: .rect(cornerRadius: 36))
        .roundedStroke(Theme.lilacBorder, cornerRadius: 36)
    }

    private var entryContent: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                Image("LoginIllustration")
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
                    // The illustration takes whatever room is left, so the page fits without scrolling.
                    .containerRelativeFrame(.vertical) { length, _ in
                        min(max(length - fixedContentHeight, 120), 320)
                    }
                    .accessibilityHidden(true)

                VStack(spacing: 8) {
                    Text("Come on in.")
                        .scaledFont(40, weight: .bold)
                        .tracking(-1.6)
                        .foregroundStyle(Theme.ink)
                    Text("Your family’s learning starts here.")
                        .scaledFont(17)
                        .foregroundStyle(Theme.muted)
                }
                .multilineTextAlignment(.center)
                .padding(.top, 4)

                VStack(alignment: .leading, spacing: 10) {
                    Text("Email address")
                        .scaledFont(16)
                        .foregroundStyle(Theme.muted)

                    AuthField(icon: "envelope", error: emailError) {
                        TextField("you@example.com", text: $email)
                            .textContentType(.emailAddress)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.send)
                            .focused($emailFocused)
                    }

                    if emailError == nil {
                        Text("Your email identifies your local family profile.")
                            .font(.footnote)
                            .foregroundStyle(Theme.muted)
                            .padding(.horizontal, 4)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)

                // Scrolls with the page instead of being pinned to the bottom.
                sendSection
                    .padding(.horizontal, 20)
                    .padding(.top, 22)
                    .padding(.bottom, 16)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        // Only scrolls when it has to (small phones, or the keyboard is open).
        .scrollBounceBehavior(.basedOnSize)
    }

    private var sendSection: some View {
        VStack(spacing: 14) {
            Button("Continue on this device", action: openProfile)
                .buttonStyle(.primaryHomeschool)

                .disabled(unlocking)
            if let unlockError {
                Text(unlockError).font(.footnote).foregroundStyle(.red)
            }
            Text("Profiles are stored on this device. Email ownership is not verified.")
                .font(.footnote).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
        }
    }

    private func openProfile() {
        attempted = true
        guard emailIsValid, !unlocking else { return }
        emailFocused = false
        let address = cleanEmail
        let returning = AccountStore.exists(address)
        unlocking = true
        unlockError = nil
        Task {
            defer { unlocking = false }
            if returning {
                do {
                    guard try await LAContext().evaluatePolicy(.deviceOwnerAuthentication,
                        localizedReason: "Open your saved family profile") else { return }
                } catch {
                    unlockError = "Unlock your device to open this profile. A device passcode is required."
                    return
                }
            }
            AccountStore.signInOrCreate(email: address, name: nil)
            onSuccess(returning)
        }
    }
}

#Preview { LoginView() }
