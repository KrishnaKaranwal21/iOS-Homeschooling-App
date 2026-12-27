import SwiftUI

/// "Report this event": opens the form, and says thanks once the report is saved.
struct EventReportCard: View {
    let event: Event
    @State private var showReport = false
    @State private var isSaved = false
    @State private var showSavedNotice = false

    var body: some View {
        Button { showReport = true } label: {
            EventInfoCard(title: "Report this event", subtitle: "Tell us if something isn’t right", showsChevron: true) {
                Image(systemName: "flag").scaledFont(20, weight: .semibold, maxScale: 1.2)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("event.report")
        // The notice waits until the form has closed.
        .sheet(isPresented: $showReport, onDismiss: showNoticeIfSaved) {
            ReportEventSheet(event: event) {
                isSaved = true
                showReport = false
            }
        }
        .alert("Report saved", isPresented: $showSavedNotice) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your report has been saved on this device.")
        }
    }

    private func showNoticeIfSaved() {
        guard isSaved else { return }
        isSaved = false
        showSavedNotice = true
    }
}
