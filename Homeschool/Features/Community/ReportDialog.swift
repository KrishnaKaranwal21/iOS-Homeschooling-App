import SwiftUI

/// Report something to the Learnook team: pick a reason, then a thank-you. Signed out (the prototype), the report
/// can't be sent, so the parent is told that instead.
struct ReportDialog: ViewModifier {
    @Binding var isPresented: Bool
    let subject: String
    let target: SafetyService.Target
    let id: UUID
    var reasons = ["Harassment or bullying", "Inappropriate content", "Spam or scam", "Safety concern about a child",
                   "Something else"]
    var onReported: (() -> Void)? = nil

    @State private var outcome: Outcome?
    private enum Outcome: Identifiable { case sent, failed; var id: Self { self } }

    func body(content: Content) -> some View {
        content
            .confirmationDialog("Why are you reporting \(subject)?", isPresented: $isPresented, titleVisibility: .visible) {
                ForEach(reasons, id: \.self) { reason in
                    Button(reason) { send(reason) }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("The Learnook team will review it. No one will know who reported.")
            }
            .alert(item: $outcome) { outcome in
                switch outcome {
                case .sent:
                    Alert(title: Text("Thanks for telling us"), message: Text("We’ll review your report."),
                          dismissButton: .default(Text("Done")) { onReported?() })
                case .failed:
                    Alert(title: Text("Couldn’t send the report"),
                          message: Text("Check your connection and try again."), dismissButton: .cancel(Text("OK")))
                }
            }
    }

    private func send(_ reason: String) {
        Task {
            guard AuthService.currentUserID != nil else { outcome = .failed; return }
            do {
                try await SafetyService.report(target, id: id, reason: reason)
                outcome = .sent
            } catch { outcome = .failed }
        }
    }
}

extension View {
    func reportDialog(isPresented: Binding<Bool>, subject: String, target: SafetyService.Target, id: UUID,
                      onReported: (() -> Void)? = nil) -> some View {
        modifier(ReportDialog(isPresented: isPresented, subject: subject, target: target, id: id, onReported: onReported))
    }
}
