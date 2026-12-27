import SwiftUI

/// What opens after "Host an event": the form, or first a sheet with what the parent's profile still misses.
struct HostEventFlow {
    fileprivate var showForm = false
    fileprivate var showMissingDetails = false
    fileprivate var showProfile = false
    /// Set by "Complete profile". The profile opens once the sheet has closed.
    fileprivate var openProfileNext = false

    /// `missing` is what other families should still know about this parent (`AppState.missingProfileItems`).
    mutating func start(missing: [String]) {
        if missing.isEmpty { showForm = true } else { showMissingDetails = true }
    }
}

extension View {
    /// Adds the pages that `HostEventFlow` opens. Attach it once, to the whole page.
    func hostEventFlow(_ flow: Binding<HostEventFlow>) -> some View {
        modifier(HostEventPages(flow: flow))
    }
}

private struct HostEventPages: ViewModifier {
    @Binding var flow: HostEventFlow
    @Environment(AppState.self) private var state

    func body(content: Content) -> some View {
        content
            .navigationDestination(isPresented: $flow.showForm) {
                HostEventView().toolbarVisibility(.visible, for: .navigationBar)
            }
            .navigationDestination(isPresented: $flow.showProfile) { ProfileView() }
            .sheet(isPresented: $flow.showMissingDetails, onDismiss: openProfileIfAsked) {
                CompleteProfileSheet(missing: state.missingProfileItems) {
                    flow.openProfileNext = true
                    flow.showMissingDetails = false
                }
            }
    }

    private func openProfileIfAsked() {
        guard flow.openProfileNext else { return }
        flow.openProfileNext = false
        flow.showProfile = true
    }
}
