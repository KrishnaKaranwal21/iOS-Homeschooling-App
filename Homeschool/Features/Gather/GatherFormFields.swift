import SwiftUI

extension View {
    /// The look of a field in the forms for hosting an event and answering a question.
    func formField(minHeight: CGFloat = 52) -> some View {
        scaledFont(16, maxScale: 1.3).gatherField(minHeight: minHeight)
    }
}

// MARK: - GatherSegmented

/// Apple's own segmented control for a few choices, such as "Free" and "Paid".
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

/// Shows a day and opens a calendar. Choosing another day closes the calendar.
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
            .foregroundStyle(Theme.ink)
            .formField()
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
        .onChange(of: date) { isPresented = false }
    }
}

// MARK: - GatherTimeField

/// Shows a time and opens a wheel to change it.
struct GatherTimeField: View {
    @Binding var date: Date
    @State private var isPresented = false

    var body: some View {
        Button { isPresented = true } label: {
            Text(date.formatted(date: .omitted, time: .shortened))
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity)
                .formField()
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
