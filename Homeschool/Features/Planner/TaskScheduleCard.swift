import SwiftUI

/// The start time in the task form. A task can also do without one: "Anytime".
struct TaskStartTime {
    var date: Date
    var isSet: Bool
    var showsPicker = false

    mutating func choose() {
        isSet = true
        showsPicker = true
    }

    mutating func clear() {
        isSet = false
        showsPicker = false
    }
}

/// When a task happens: its date, start time and repeats.
struct TaskScheduleCard: View {
    @Binding var activity: WeekActivity
    @Binding var startTime: TaskStartTime
    let week: WeeklyPlan
    @State private var showDate = false

    var body: some View {
        VStack(spacing: 0) {
            dateRow
            TaskRowDivider()
            timeRow
            TaskRowDivider()
            repeatRow
        }
        .taskRowsCard()
    }

    @ViewBuilder
    private var dateRow: some View {
        Button { withAnimation { showDate.toggle() } } label: {
            TaskFieldRow(title: "Date", value: activity.date.formatted(.dateTime.day().month(.abbreviated).year()))
        }
        .buttonStyle(.plain)
        if showDate {
            DatePicker("Activity date", selection: $activity.date, in: week.weekStart...week.weekEnd,
                       displayedComponents: .date)
                .datePickerStyle(.graphical).labelsHidden()
        }
    }

    @ViewBuilder
    private var timeRow: some View {
        Menu {
            Button("Anytime") { startTime.clear() }
            Button("Choose a time") { startTime.choose() }
        } label: {
            TaskFieldRow(title: "Time", value: startTime.isSet
                         ? startTime.date.formatted(date: .omitted, time: .shortened) : "Anytime")
        }
        if startTime.showsPicker {
            DatePicker("Start time", selection: $startTime.date, displayedComponents: .hourAndMinute)
                .padding(.vertical, 8)
        }
    }

    private var repeatRow: some View {
        Menu {
            Picker("Repeat", selection: $activity.repeatRule) {
                ForEach(ActivityRepeat.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
        } label: {
            TaskFieldRow(title: "Repeat", value: activity.repeatRule.rawValue)
        }
    }
}
