import SwiftUI

/// The calendar for a child's date of birth, shown in a popover. Tapping a day picks it and closes the calendar.
struct BirthDateCalendar: ViewModifier {
    @Binding var isPresented: Bool
    let date: Date?
    let onPick: (Date) -> Void
    /// Marked while there is no date yet, so the calendar opens ten years ago.
    @State private var draft = Calendar.current.date(byAdding: .year, value: -10, to: .now) ?? .now

    func body(content: Content) -> some View {
        content.popover(isPresented: $isPresented) {
            DatePicker("Date of birth", selection: Binding(get: { date ?? draft }, set: pick), in: ...Date.now,
                       displayedComponents: .date)
                .datePickerStyle(.graphical)
                .labelsHidden()
                .padding(12)
                .frame(width: 330)
                .presentationCompactAdaptation(.popover)
        }
    }

    private func pick(_ newDate: Date) {
        draft = newDate
        onPick(newDate)
        isPresented = false
    }
}

extension View {
    func birthDateCalendar(isPresented: Binding<Bool>, date: Date?, onPick: @escaping (Date) -> Void) -> some View {
        modifier(BirthDateCalendar(isPresented: isPresented, date: date, onPick: onPick))
    }
}
