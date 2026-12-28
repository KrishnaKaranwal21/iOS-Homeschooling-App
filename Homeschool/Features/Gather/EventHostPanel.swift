import SwiftUI

/// Tells the host how many families are coming and how many questions wait for an answer.
struct EventHostPanel: View {
    let event: Event
    let onShowQuestions: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "star.fill")
                .scaledFont(17, maxScale: 1.2)
                .foregroundStyle(Theme.ink)
                .frame(width: 42, height: 42)
                .background(Circle().fill(Theme.surface.opacity(0.8)))

            VStack(alignment: .leading, spacing: 2) {
                Text("You’re hosting this event").rowTitle()
                Text(event.registeredCount == 1 ? "1 family registered" : "\(event.registeredCount) families registered")
                    .rowDetail()
            }
            Spacer(minLength: 8)
            if event.unansweredCount > 0 {
                Button(action: onShowQuestions) {
                    Text("\(event.unansweredCount) new")
                        .scaledFont(14, weight: .semibold, maxScale: 1.2)
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 14)
                        .frame(height: 36)
                        .background(Capsule().fill(Theme.buttonFill))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(event.unansweredCount) new questions. Show questions")
            }
        }
        .padding(14)
        .background(Theme.pink.opacity(0.65), in: .rect(cornerRadius: 24))
    }
}
