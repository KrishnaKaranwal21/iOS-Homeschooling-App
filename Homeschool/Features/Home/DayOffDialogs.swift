import SwiftUI

/// The questions behind "Take today off". Either the whole week moves one day later, or today's tasks move to one day.
private struct DayOffDialogs: ViewModifier {
    @Binding var isPresented: Bool
    let plan: WeeklyPlan
    let child: Child
    let day: String
    let onChoose: (AppState.DayOffChoice) -> Void

    // The second question, which depends on the first answer.
    @State private var asksForMoveDay = false
    @State private var asksForFreeDay = false
    @State private var confirmsShift = false

    private var freeDays: [String] { plan.freeDays(after: day, child: child) }

    /// "Friday" when that is the last learning day after today. When everything shifts, its tasks have no later day.
    private var lastDayName: String? {
        plan.daysAfter(day).last { child.learningDays.contains($0) }.map { WeeklyPlan.fullName(of: $0) }
    }

    func body(content: Content) -> some View {
        content
            .confirmationDialog("Take today off?", isPresented: $isPresented, titleVisibility: .visible) {
                Button("Shift everything by a day") {
                    if freeDays.isEmpty { confirmsShift = true } else { asksForFreeDay = true }
                }
                if !plan.daysAfter(day).isEmpty {
                    Button("Move to another day") { asksForMoveDay = true }
                }
                cancelButton
            } message: {
                Text("It won’t count as skipped.")
            }
            .confirmationDialog("Move today to", isPresented: $asksForMoveDay, titleVisibility: .visible) {
                ForEach(plan.daysAfter(day), id: \.self) { target in
                    Button(dateText(for: target)) { onChoose(.move(to: target)) }
                }
                cancelButton
            }
            .confirmationDialog("Add a learning day?", isPresented: $asksForFreeDay, titleVisibility: .visible) {
                ForEach(freeDays, id: \.self) { freeDay in
                    Button(dateText(for: freeDay)) { onChoose(.shift(freeDay: freeDay)) }
                }
                Button("No, use next week") { onChoose(.shift(freeDay: nil)) }
                cancelButton
            } message: {
                if let lastDayName {
                    Text("Every day moves one day later. Pick a free day to catch up, or \(lastDayName)’s tasks go to next week.")
                } else {
                    Text("Pick a free day for today’s tasks, or they go to next week.")
                }
            }
            .confirmationDialog("Shift everything by a day?", isPresented: $confirmsShift, titleVisibility: .visible) {
                Button("Shift") { onChoose(.shift(freeDay: nil)) }
                cancelButton
            } message: {
                if let lastDayName {
                    Text("Every day moves one day later. \(lastDayName)’s tasks go to next week.")
                } else {
                    Text("Today’s tasks go to next week.")
                }
            }
    }

    private var cancelButton: some View { Button("Cancel", role: .cancel) {} }

    /// "Wednesday 30 Dec"
    private func dateText(for day: String) -> String {
        plan.date(for: day).formatted(.dateTime.weekday(.wide).day().month(.abbreviated))
    }
}

extension View {
    /// Asks how to take `day` off, and calls `onChoose` with the answer.
    func dayOffDialogs(isPresented: Binding<Bool>, plan: WeeklyPlan, child: Child, day: String,
                       onChoose: @escaping (AppState.DayOffChoice) -> Void) -> some View {
        modifier(DayOffDialogs(isPresented: isPresented, plan: plan, child: child, day: day, onChoose: onChoose))
    }
}
