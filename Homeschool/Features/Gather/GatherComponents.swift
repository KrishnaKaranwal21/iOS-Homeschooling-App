import SwiftUI

// MARK: - GatherSegmented

/// Native segmented control. On iOS 26 and newer it renders as Liquid Glass with a white sliding
/// highlight, matching the "Tuesday / Whole week" switch on the Progress page.
struct GatherSegmented<Value: Hashable>: View {
    let options: [Value]
    @Binding var selection: Value
    let title: (Value) -> String

    var body: some View {
        Picker("Selection", selection: $selection) {
            ForEach(options, id: \.self) { option in
                Text(title(option)).tag(option)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .tint(.white)
        .frame(height: 48)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

// MARK: - GatherDateField

/// Tap to open a calendar. Choosing a day saves it and closes the calendar.
struct GatherDateField: View {
    @Binding var date: Date
    @State private var isPresented = false

    var body: some View {
        Button { isPresented = true } label: {
            HStack {
                Text(date.formatted(.dateTime.weekday(.wide)))
                Spacer()
                Text(date.formatted(.dateTime.month(.abbreviated).day().year()))
            }
            .scaledFont(16, maxScale: 1.3)
            .foregroundStyle(Theme.ink)
            .gatherField()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .popover(isPresented: $isPresented) {
            DatePicker("Date", selection: $date, in: Date.now..., displayedComponents: .date)
                .datePickerStyle(.graphical)
                .labelsHidden()
                .padding(12)
                .frame(width: 330)
                .presentationCompactAdaptation(.popover)
        }
        // Choosing a day saves it and closes the calendar.
        .onChange(of: date) { isPresented = false }
    }
}

// MARK: - GatherTimeField

struct GatherTimeField: View {
    @Binding var date: Date
    @State private var isPresented = false

    var body: some View {
        Button { isPresented = true } label: {
            Text(date.formatted(date: .omitted, time: .shortened))
                .scaledFont(16, maxScale: 1.3)
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity)
                .gatherField()
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .popover(isPresented: $isPresented) {
            DatePicker("Time", selection: $date, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .frame(width: 240)
                .padding(8)
                .presentationCompactAdaptation(.popover)
        }
    }
}
