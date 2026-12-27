import SwiftUI

/// The second step of signing in with an email address: the parent types the 6-digit code from the email.
struct VerifyCodeView: View {
    /// Accepted for every account, but only while the app has no server (`Backend.isConfigured`).
    static let demoCode = "000000"
    private static let codeLength = 6
    private static let secondsUntilResend = 30

    let email: String
    var onBack: () -> Void = {}
    var onVerified: () -> Void = {}

    @State private var code = ""
    @State private var isChecking = false
    @State private var isVerified = false
    @State private var showError = false
    /// Counts the wrong codes. Every new one shakes the boxes.
    @State private var wrongCodes = 0
    @State private var secondsLeft = Self.secondsUntilResend
    /// Counts how often the parent asked for a new code. Every new one starts the countdown again.
    @State private var resends = 0
    @FocusState private var isFocused: Bool

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 28) {
                Button(action: onBack) {
                    Label("Back", systemImage: "chevron.left")
                }
                .foregroundStyle(Theme.ink)

                header
                codeBoxes
                if showError {
                    AuthErrorText("That code isn’t right. Try again.").transition(.opacity)
                }
                resendRow
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .onAppear { isFocused = true }
        .task(id: resends) {
            secondsLeft = Self.secondsUntilResend
            while secondsLeft > 0 {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
                secondsLeft -= 1
            }
        }
        .sensoryFeedback(.error, trigger: wrongCodes)
        .sensoryFeedback(.success, trigger: isVerified)
        .animation(.snappy, value: showError)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 18) {
            Image(systemName: "envelope")
                .scaledFont(24)
                .foregroundStyle(Theme.ink)
                .frame(width: 56, height: 56)
                .background(Theme.blush, in: .circle)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 10) {
                Text("Check your\nemail.")
                    .scaledFont(32, weight: .bold, maxScale: 1.15)
                    .tracking(-1)
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                Text("We sent a 6-digit code to \(Text(email).fontWeight(.semibold).foregroundStyle(Theme.ink)).")
                    .scaledFont(16, maxScale: 1.3)
                    .foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - The code

    private var codeBoxes: some View {
        ZStack {
            HStack(spacing: 10) {
                ForEach(0..<Self.codeLength, id: \.self) { box(at: $0) }
            }
            .modifier(ShakeEffect(shakes: CGFloat(wrongCodes)))

            // The real text field. It can't be seen, but it opens the keyboard and lets iOS fill in the code.
            TextField("", text: $code)
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
                .focused($isFocused)
                .foregroundStyle(.clear)
                .tint(.clear)
                .opacity(0.02)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .onChange(of: code) { codeChanged() }
        }
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Verification code")
        .accessibilityValue(code.isEmpty ? "Empty" : code)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { isFocused = true }
    }

    private func box(at index: Int) -> some View {
        let digits = Array(code)
        let isFilled = index < digits.count
        let isActive = isFocused && index == min(digits.count, Self.codeLength - 1)
        let border = showError ? Color.red.opacity(0.7) : isActive ? Theme.ink : isFilled ? Theme.pinkBorder : Theme.cardBorder

        return Text(isFilled ? String(digits[index]) : "")
            .scaledFont(26, weight: .semibold)
            .monospacedDigit()
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 60)
            .background(Theme.surface, in: .rect(cornerRadius: 16))
            .roundedStroke(border, cornerRadius: 16, lineWidth: isActive || showError ? 1.5 : 1)
    }

    // MARK: - Asking for a new code

    private var resendRow: some View {
        HStack(spacing: 4) {
            Text("Didn’t get it?").foregroundStyle(Theme.muted)
            if secondsLeft > 0 {
                Text("Resend in 0:\(secondsLeft.formatted(.number.precision(.integerLength(2...))))")
                    .monospacedDigit()
                    .foregroundStyle(Theme.muted)
            } else {
                Button("Resend code", action: resend).fontWeight(.semibold)
            }
        }
        .font(.subheadline)
    }

    private func resend() {
        code = ""
        showError = false
        resends += 1
        isFocused = true
        if Backend.isConfigured {
            Task { try? await AuthService.sendCode(to: email) }
        }
    }

    // MARK: - Checking the code

    private func codeChanged() {
        let digits = String(code.filter(\.isNumber).prefix(Self.codeLength))
        guard digits == code else {
            code = digits   // calls this function again
            return
        }
        if !digits.isEmpty { showError = false }
        if digits.count == Self.codeLength { verify() }
    }

    private func verify() {
        guard !isChecking else { return }
        guard Backend.isConfigured else {
            if code == Self.demoCode { accept() } else { reject() }
            return
        }
        isChecking = true
        Task {
            do {
                try await AuthService.verify(email: email, code: code)
                accept()
            } catch {
                reject()
            }
            isChecking = false
        }
    }

    private func accept() {
        isFocused = false
        isVerified = true
        Task {
            try? await Task.sleep(for: .milliseconds(300))
            onVerified()
        }
    }

    private func reject() {
        showError = true
        withAnimation(.linear(duration: 0.4)) { wrongCodes += 1 }
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            code = ""
            isFocused = true
        }
    }
}

// MARK: - ShakeEffect

/// Moves the boxes left and right twice each time `shakes` goes up by one.
private struct ShakeEffect: GeometryEffect {
    var shakes: CGFloat

    var animatableData: CGFloat {
        get { shakes }
        set { shakes = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 8 * sin(shakes * .pi * 4), y: 0))
    }
}

#Preview {
    VerifyCodeView(email: "maya@gmail.com")
}
