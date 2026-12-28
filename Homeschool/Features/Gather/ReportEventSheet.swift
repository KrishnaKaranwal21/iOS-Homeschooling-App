import SwiftUI

/// The form to report an event: a reason and, if the parent wants, some details.
struct ReportEventSheet: View {
    let event: Event
    let onSaved: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var reason: EventReportReason?
    @State private var details = ""
    @State private var saveError = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(event.title).font(.headline).foregroundStyle(Theme.ink)
                    Text("Tell us what’s wrong with this event.")
                        .font(.subheadline).foregroundStyle(Theme.secondary)
                }
                Section("Reason") {
                    ForEach(EventReportReason.allCases) { reasonRow($0) }
                }
                Section {
                    TextField("Add details (optional)", text: $details, axis: .vertical)
                        .lineLimit(4...8)
                } header: {
                    Text("More information")
                } footer: {
                    Text(AuthService.currentUserID != nil
                         ? "Reports go to the Learnook team for review. The host won’t know who reported."
                         : "Reports are currently saved on this device. They aren’t sent to an organizer or moderation team.")
                }
                Section {
                    Button("Save report", action: save)
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .disabled(reason == nil)
                }
            }
            .tint(Theme.accent)
            .navigationTitle("Report this event")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .alert("Couldn’t save report", isPresented: $saveError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Your existing reports are unchanged. Please try again.")
            }
        }
        .presentationDragIndicator(.visible)
    }

    private func reasonRow(_ option: EventReportReason) -> some View {
        let isChosen = reason == option
        return Button { reason = option } label: {
            HStack(spacing: 14) {
                Text(option.rawValue).foregroundStyle(Theme.ink)
                Spacer(minLength: 4)
                Image(systemName: isChosen ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isChosen ? Theme.accent : Theme.checkBorder)
            }
            .frame(minHeight: 30)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private func save() {
        guard let reason else { return }
        do {
            try SafetyService.report(event, reason: reason, details: details.trimmed)
            onSaved()
        } catch {
            saveError = true
        }
    }
}
