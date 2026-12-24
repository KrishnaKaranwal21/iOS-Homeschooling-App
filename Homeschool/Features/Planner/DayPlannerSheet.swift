import SwiftUI

/// The day planner, shown as a full screen from Progress.
struct DayPlannerSheet: View {
    @Environment(AppState.self) private var state
    var initialDay: String? = nil
    var onSelectDate: (Date) -> Void = { _ in }

    var body: some View {
        WeekPlanPage(child: state.child, savedPlan: state.weeklyPlans[state.child.id.uuidString],
                     initialDay: initialDay, backTitle: "", onAddChild: {},
                     isSheet: true, onSelectDate: onSelectDate)
            .id(state.child.id)
    }
}
