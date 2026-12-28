import SwiftUI
import EventKitUI

/// Apple's own page for a new calendar entry, filled in with the event. The parent picks a calendar and saves it.
struct EventCalendarSheet: UIViewControllerRepresentable {
    let event: Event
    let onSaved: () -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> EKEventEditViewController {
        let store = EKEventStore()
        let entry = EKEvent(eventStore: store)
        entry.title = event.title
        entry.startDate = event.start
        entry.endDate = event.end
        entry.location = event.locationOnOneLine
        entry.url = event.onlineURL
        entry.notes = "\(event.about)\nHosted by \(event.host)."

        let controller = EKEventEditViewController()
        controller.eventStore = store
        controller.event = entry
        controller.editViewDelegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: EKEventEditViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator { isSaved in
            if isSaved { onSaved() }
            dismiss()
        }
    }

    final class Coordinator: NSObject, EKEventEditViewDelegate {
        let onFinish: (_ isSaved: Bool) -> Void

        init(onFinish: @escaping (Bool) -> Void) { self.onFinish = onFinish }

        func eventEditViewController(_ controller: EKEventEditViewController,
                                     didCompleteWith action: EKEventEditViewAction) {
            onFinish(action == .saved)
        }
    }
}
