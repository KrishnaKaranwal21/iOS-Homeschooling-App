import SwiftUI

/// The form to register for an event. What the parent typed and the rules are in `RegistrationForm`.
struct RegistrationView: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @State private var form: RegistrationForm
    @State private var showConfirmation = false

    private var event: Event { form.event }

    init(event: Event) {
        _form = State(initialValue: RegistrationForm(event: event))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Registration").pageTitle()
                eventCard
                parentSection
                childSection
                attendanceSection
                if !event.isFree { paymentSection }
                confirmSection
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .scrollNavigationTitle("Registration")
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.background)
        .navigationBarTitleDisplayMode(.inline)
        .hidesTabBar()
        .onAppear { form.fillIn(from: state) }
        .animation(.snappy, value: form.staysWithChild)
        .fullScreenCover(isPresented: $showConfirmation, onDismiss: { dismiss() }) {
            GatherConfirmationSheet(event: event)
        }
    }

    private var eventCard: some View {
        HStack(spacing: 16) {
            EventCover(event: event)
                .frame(width: 84, height: 84)
                .clipShape(.rect(cornerRadius: 18))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(event.title)
                    .scaledFont(21, weight: .bold, maxScale: 1.25)
                    .tracking(-0.4)
                    .lineLimit(2)
                Text("\(event.start.formatted(.dateTime.weekday(.wide))) · \(event.time)")
                    .scaledFont(15, maxScale: 1.3)
                Text(event.mode == .online ? "Online" : "\(event.locationLines.title) · \(event.locality)")
                    .scaledFont(14, maxScale: 1.3)
                    .opacity(0.8)
                    .lineLimit(2)
            }
            .foregroundStyle(Theme.ink)
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.lilac, in: .rect(cornerRadius: 28))
        .accessibilityElement(children: .combine)
    }

    // MARK: - Parent

    private var parentSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Parent or guardian").formHeading()
            Text(form.usesLastAnswers
                 ? "Filled in from your last registration. Change anything you need."
                 : "We’ll send the event details to you. All fields are required unless marked optional.")
                .scaledFont(15, maxScale: 1.3)
                .foregroundStyle(Theme.gatherText)

            RegistrationField("Full name") {
                TextField("Your full name", text: $form.registrant.parentName)
                    .textContentType(.name)
            }
            RegistrationField("Email address") {
                TextField("you@example.com", text: $form.registrant.email)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            RegistrationField("Mobile number") {
                PhoneField(number: $form.registrant.mobile)
            }
        }
    }

    // MARK: - Children

    private var childSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(form.hasSeveralChildren ? "Little explorers" : "Little explorer").formHeading()
            switch form.children.count {
            case 0: typedChild
            case 1: RegistrationField("Registering") { RegistrationChildLabel(child: form.children[0]) }
            default: childChoice
            }
            RegistrationField("Allergies or support needs (optional)") {
                TextField("Anything we should know?", text: $form.registrant.notes)
            }
        }
    }

    private var typedChild: some View {
        HStack(alignment: .top, spacing: 12) {
            RegistrationField("Child’s full name") {
                TextField("Child’s name", text: $form.registrant.childName)
                    .textContentType(.givenName)
            }
            RegistrationField("Age") {
                TextField("8", text: $form.registrant.childAge)
                    .keyboardType(.numberPad)
            }
            .frame(width: 112)
        }
    }

    private var childChoice: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Who is coming?")
                .scaledFont(15, maxScale: 1.3)
                .foregroundStyle(Theme.ink)
            Text("Select each child who will join. You pay for one place per child.")
                .scaledFont(13, maxScale: 1.3)
                .foregroundStyle(Theme.gatherText)
            ForEach(form.children) { child in
                RegistrationChildRow(child: child, isSelected: form.selectedIDs.contains(child.id)) {
                    form.toggle(child)
                }
            }
        }
    }

    // MARK: - Staying, and paying

    /// The host decides whether parents stay. The parent agrees to it, and chooses when the host leaves it open.
    private var attendanceSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            switch event.parentPresence {
            case .required:
                EmptyView()
            case .optional:
                VStack(alignment: .leading, spacing: 8) {
                    Text("Will you stay with \(form.childLabel)?")
                        .scaledFont(16, weight: .semibold, maxScale: 1.3)
                        .foregroundStyle(Theme.ink)
                    GatherSegmented(options: [true, false], selection: $form.staysWithChild) {
                        $0 ? "I’ll stay" : "Drop-off"
                    }
                    Text("You are welcome to stay or drop off \(form.childLabel).")
                        .scaledFont(13, maxScale: 1.3)
                        .foregroundStyle(Theme.gatherText)
                }
            case .dropOffOnly:
                RegistrationNotice("This is an independent session for learners. Please drop off and collect \(form.childLabel) on time.",
                                   symbol: "figure.walk.departure")
            }
            RegistrationCheckbox(form.consentText, isOn: $form.givesConsent)
        }
    }

    private var paymentSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Payment").formHeading()
            costs
            RegistrationNotice("No refunds. \(form.totalText) is non-refundable, even if you don’t attend. Paid places can’t be cancelled.",
                               symbol: "exclamationmark.triangle.fill", tint: .orange)
            RegistrationCheckbox("I understand this payment won’t be refunded.", isOn: $form.acceptsNoRefund)
        }
    }

    private var costs: some View {
        VStack(spacing: 10) {
            if form.hasSeveralChildren {
                costRow("Price per child", event.priceText)
                costRow("Children", "× \(form.places)")
                Rectangle().fill(Theme.ink.opacity(0.08)).frame(height: 1)
            }
            costRow("Total", form.totalText, isTotal: true)
        }
        .padding(16)
        .background(Theme.surface, in: .rect(cornerRadius: 18))
        .roundedStroke(Theme.cardBorder, cornerRadius: 18)
        .animation(.snappy, value: form.places)
        .accessibilityElement(children: .combine)
    }

    private func costRow(_ title: String, _ value: String, isTotal: Bool = false) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
        }
        .scaledFont(isTotal ? 18 : 16, weight: isTotal ? .bold : .regular, maxScale: 1.3)
        .foregroundStyle(Theme.ink)
    }

    // MARK: - Confirming

    private var confirmSection: some View {
        VStack(spacing: 12) {
            Button(event.isFree ? "Confirm registration" : "Pay \(form.totalText) & confirm", action: confirm)
                .buttonStyle(.primaryHomeschool(isDimmed: !form.isComplete))
            Text(event.isFree
                 ? "Your confirmation will be sent by email. You can cancel any time."
                 : "Your confirmation will be sent by email.")
                .scaledFont(14, maxScale: 1.3)
                .foregroundStyle(Theme.gatherText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
        .padding(.top, 4)
    }

    private func confirm() {
        guard form.isComplete else { return }
        state.register(event, as: form.registrant, accompanying: form.isAccompanying, places: form.places)
        showConfirmation = true
    }
}
