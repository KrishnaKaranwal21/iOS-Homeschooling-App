import SwiftUI

/// The day's completed tasks, folded away behind one line.
struct HomeCompletedTasks<Row: View>: View {
    let tasks: [HomeLearningTask]
    let motion: Animation
    @Binding var isOpen: Bool
    @ViewBuilder let row: (HomeLearningTask) -> Row

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Button {
                withAnimation(motion) { isOpen.toggle() }
            } label: {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                    Text("Completed · \(tasks.count)").cardTitle()
                    Spacer()
                    Image(systemName: "chevron.down").accessibilityHidden(true)
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                }
                .foregroundStyle(Theme.secondary).frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.completed")
            .accessibilityValue(isOpen ? "Expanded" : "Collapsed")
            if isOpen {
                ForEach(tasks) { task in
                    row(task)
                        .opacity(0.75)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
    }
}
