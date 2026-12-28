import Foundation

/// What a parent fills in to register for an event, and what follows from it: the number of places, the price, the
/// text they agree to, and whether everything is complete.
struct RegistrationForm {
    let event: Event
    var registrant = Registrant()
    /// The family's children. When none has a name yet, the parent types the child's details instead.
    private(set) var children: [Child] = []
    /// The children who will join. Each one needs a place, so the price follows this count.
    private(set) var selectedIDs: Set<Child.ID> = []
    var staysWithChild = true
    var givesConsent = false
    var acceptsNoRefund = false
    /// True when the form started with the answers from the last registration.
    private(set) var usesLastAnswers = false
    private var isFilledIn = false

    init(event: Event) { self.event = event }

    // MARK: - Filling it in

    /// Starts with the last registration, or else with the parent's account and the child they are looking at.
    mutating func fillIn(from state: AppState) {
        // The page can appear more than once. That must not undo what the parent typed.
        guard !isFilledIn else { return }
        isFilledIn = true
        children = state.children.filter { !$0.name.isBlank }

        if let last = state.savedRegistrant {
            registrant = last
            usesLastAnswers = true
        } else {
            if let account = state.account {
                registrant.parentName = account.name
                registrant.email = account.email
                registrant.mobile = account.mobile ?? ""
            }
            registrant.childName = state.child.name
            registrant.childAge = state.child.age.map { String($0) } ?? ""
        }

        if let first = children.first {
            let current = children.first { $0.id == state.child.id }
            selectedIDs = [current?.id ?? first.id]
            copySelectedChildren()
        }
    }

    /// Adds a child or takes it out. At least one child always stays selected.
    mutating func toggle(_ child: Child) {
        guard selectedIDs != [child.id] else { return }
        selectedIDs.toggle(child.id)
        copySelectedChildren()
    }

    private mutating func copySelectedChildren() {
        let selected = children.filter { selectedIDs.contains($0.id) }
        registrant.childName = selected.map(\.name).joined(separator: " & ")
        registrant.childAge = selected.compactMap(\.age).map { String($0) }.joined(separator: " & ")
    }

    // MARK: - Places and price

    /// One place for each selected child, or one for a child typed in by hand.
    var places: Int { max(selectedIDs.count, 1) }
    var hasSeveralChildren: Bool { places > 1 }

    var totalText: String {
        guard let price = event.price else { return "Free" }
        return (price * places).formatted(.currency(code: "INR").precision(.fractionLength(0)))
    }

    // MARK: - The host's rule about parents

    /// Whether the parent will be there. The parent only chooses when the host leaves it open.
    var isAccompanying: Bool {
        switch event.parentPresence {
        case .required: true
        case .optional: staysWithChild
        case .dropOffOnly: false
        }
    }

    var childLabel: String {
        registrant.childName.isBlank ? "your child" : registrant.childName.trimmed
    }

    var consentText: String {
        let whose = hasSeveralChildren ? "these children’s" : "this child’s"
        let consent = "I’m \(whose) parent or guardian and consent to their participation"
        return isAccompanying
            ? "\(consent). I’ll stay with them throughout the event."
            : "\(consent) without me. I’ll drop them off and collect them on time."
    }

    // MARK: - Is everything there?

    var isComplete: Bool {
        !registrant.parentName.isBlank
            && registrant.email.contains("@")
            && !registrant.childName.isBlank
            && givesConsent
            && (event.isFree || acceptsNoRefund)
    }
}
