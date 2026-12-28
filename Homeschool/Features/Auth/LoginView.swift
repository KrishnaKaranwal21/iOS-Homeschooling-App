import SwiftUI

/// Signing in with Apple, Google or a code sent by email. An email address without an account gets a new one.
struct LoginView: View {
    /// Called after signing in. `true` when the account already existed.
    var onSuccess: (_ returning: Bool) -> Void = { _ in }

    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.isLandscape) private var isLandscape

    @State private var email = ""
    @State private var didTryEmail = false
    @State private var isSendingCode = false
    @State private var sendError: String?
    /// True while the parent types the code from the email.
    @State private var isVerifying = false
    @State private var loadingProvider: SocialProvider?
    @State private var socialError: String?
    @FocusState private var isEmailFocused: Bool

    private var isWide: Bool { sizeClass == .regular }
    private var cleanEmail: String { email.trimmed }

    /// What is wrong with the email address. Empty until the parent tries to continue with it.
    private var emailError: String? {
        guard didTryEmail, !cleanEmail.isEmailAddress else { return nil }
        return cleanEmail.isEmpty ? "Enter your email" : "Enter a valid email address"
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            if isVerifying {
                VerifyCodeView(email: cleanEmail,
                               onBack: { showVerifying(false) },
                               onVerified: { finish(email: cleanEmail, name: nil) })
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            } else {
                Group {
                    if isWide { widePage } else { phonePage }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .onSubmit(sendCode)
                .transition(.move(edge: .leading).combined(with: .opacity))
            }
        }
        .foregroundStyle(Theme.ink)
    }

    // MARK: - iPhone

    private var phonePage: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                illustration
                    .frame(maxWidth: .infinity)
                    // The picture takes whatever room the rest leaves (about 525), so the page fits without scrolling.
                    .containerRelativeFrame(.vertical) { height, _ in min(max(height - 525, 120), 320) }
                titles
                    .padding(.top, 4)
                Group {
                    socialButtons.padding(.top, 20)
                    orDivider.padding(.top, 20)
                    emailSection.padding(.top, 18)
                    // Scrolls with the page instead of being pinned to the bottom.
                    sendSection.padding(.top, 22).padding(.bottom, 16)
                }
                .padding(.horizontal, 20)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        // Only scrolls when it has to (small phones, or the keyboard is open).
        .scrollBounceBehavior(.basedOnSize)
    }

    // MARK: - iPad

    /// The picture with the form next to it, or below it when the iPad is upright.
    private var widePage: some View {
        let content = Group {
            if isLandscape {
                HStack(spacing: 64) {
                    welcome.frame(maxWidth: 420)
                    form
                }
            } else {
                VStack(spacing: 36) {
                    welcome
                    form
                }
            }
        }
        .padding(40)
        .frame(maxWidth: .infinity)

        // In the middle when it fits. Scrolls when the keyboard takes the room.
        return ViewThatFits(in: .vertical) {
            content.frame(maxHeight: .infinity)
            ScrollView { content }
                .scrollDismissesKeyboard(.interactively)
        }
    }

    private var welcome: some View {
        VStack(spacing: 12) {
            illustration.frame(maxHeight: isLandscape ? 360 : 280)
            titles
        }
    }

    private var form: some View {
        VStack(spacing: 18) {
            socialButtons
            orDivider
            emailSection
            sendSection
        }
        .padding(32)
        .frame(maxWidth: 500)
        .lilacCard(cornerRadius: 36)
    }

    // MARK: - Sections

    private var illustration: some View {
        Image("LoginIllustration")
            .resizable()
            .scaledToFit()
            .accessibilityHidden(true)
    }

    private var titles: some View {
        VStack(spacing: isWide ? 12 : 8) {
            Text("Come on in.")
                .scaledFont(isWide ? 46 : 40, weight: .bold)
                .tracking(isWide ? -1.8 : -1.6)
            Text("Your family’s learning starts here.")
                .scaledFont(isWide ? 18 : 17)
                .foregroundStyle(Theme.muted)
        }
        .multilineTextAlignment(.center)
    }

    private var socialButtons: some View {
        VStack(spacing: 14) {
            ForEach([SocialProvider.apple, .google], id: \.self) { provider in
                SocialButton(provider: provider, isLoading: loadingProvider == provider) { signIn(with: provider) }
            }
            if let socialError {
                AuthErrorText(socialError).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .disabled(loadingProvider != nil)
    }

    private var orDivider: some View {
        HStack(spacing: 14) {
            Rectangle().fill(Theme.lavender.opacity(0.6)).frame(height: 1)
            Text("or continue with email")
                .scaledFont(15)
                .foregroundStyle(Theme.muted)
                .fixedSize()
            Rectangle().fill(Theme.lavender.opacity(0.6)).frame(height: 1)
        }
    }

    private var emailSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Email address")
                .scaledFont(16)
                .foregroundStyle(Theme.muted)
            VStack(alignment: .leading, spacing: 6) {
                emailField
                if let emailError {
                    AuthErrorText(emailError).padding(.horizontal, 4)
                }
            }
            if let sendError {
                AuthErrorText(sendError).padding(.horizontal, 4)
            } else if emailError == nil {
                Text("We’ll email you a one-time code.")
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
                    .padding(.horizontal, 4)
            }
        }
    }

    private var emailField: some View {
        HStack(spacing: 12) {
            Image(systemName: "envelope")
                .scaledFont(17)
                .foregroundStyle(Theme.systemGray)
                .frame(width: 24)
            TextField("you@example.com", text: $email)
                .textContentType(.emailAddress)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.send)
                .focused($isEmailFocused)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 54)
        .insetCard()
        .roundedStroke(emailError == nil ? Color.clear : Color.red.opacity(0.7), cornerRadius: Theme.insetRadius)
    }

    private var sendSection: some View {
        VStack(spacing: 14) {
            Button(isSendingCode ? "Sending…" : "Send code", action: sendCode)
                .buttonStyle(.primaryHomeschool)
                .disabled(isSendingCode)

            Text(legalText)
                .font(.footnote)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .tint(Color(hex: 0x6B5BE2))
        }
    }

    /// Made here and not inside `Text(…)`, because `Text` doesn't fill in the address of a link.
    private var legalText: LocalizedStringKey {
        let text = "By continuing, you agree to our [Terms of Service](\(AppInfo.termsURL)) and [Privacy Policy](\(AppInfo.privacyURL))."
        return LocalizedStringKey(text)
    }

    // MARK: - Actions

    private func sendCode() {
        didTryEmail = true
        sendError = nil
        guard cleanEmail.isEmailAddress, !isSendingCode else { return }
        // Without a server no email is sent, and the next page takes `VerifyCodeView.demoCode`.
        guard Backend.isConfigured else { showVerifying(true); return }
        isSendingCode = true
        Task {
            do {
                try await AuthService.sendCode(to: cleanEmail)
                showVerifying(true)
            } catch {
                sendError = error.localizedDescription
            }
            isSendingCode = false
        }
    }

    private func showVerifying(_ isOn: Bool) {
        isEmailFocused = false
        withAnimation(.snappy) { isVerifying = isOn }
    }

    private func signIn(with provider: SocialProvider) {
        guard loadingProvider == nil else { return }
        loadingProvider = provider
        socialError = nil
        isEmailFocused = false
        Task {
            do {
                let profile = try await SocialAuth.signIn(with: provider)
                loadingProvider = nil
                finish(email: profile.email, name: profile.name)
            } catch {
                loadingProvider = nil
                socialError = "Couldn’t continue with \(provider.title). Please try again."
            }
        }
    }

    /// Signs in to the account with this email address, or makes a new one.
    private func finish(email: String, name: String?) {
        let returning = AccountStore.exists(email)
        AccountStore.signInOrCreate(email: email, name: name)
        onSuccess(returning)
    }
}

#Preview {
    LoginView()
}
