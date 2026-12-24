import SwiftUI

/// Child-setup step for choosing learning days and hours per day.
struct RhythmStep: View {
    @Binding var child: Child
    /// Asked when a child is first set up or added: families rarely start on the day they join.
    var asksStartDate = false
    /// True once the parent taps "Pick a date".
    @State private var picksDate = false

    private var weeklyHours: Int { child.learningDays.count * child.hoursPerDay }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            SetupHeader(title: "A little structure. Plenty of room.", subtitle: "What feels doable for your child?")
            daysCard
            HStack(spacing: 12) {
                StepperCard(title: "Learning time", unit: "hours / day",
                            value: $child.hoursPerDay, range: 1...8, color: Theme.pink)
                StepperCard(title: "Your help", unit: "hours / day, up to",
                            value: $child.supportHours, range: 0...8, color: Theme.lavender)
            }
            weeklySummary
            if asksStartDate { startCard }
        }
        .onAppear {
            if asksStartDate, child.startDate == nil { child.startDate = Calendar.current.startOfDay(for: .now) }
        }
    }

    // MARK: - Start date

    private enum StartChoice: String, CaseIterable, Identifiable {
        case today = "Today", tomorrow = "Tomorrow", nextMonday = "Next Monday", other = "Pick a date"
        var id: String { rawValue }
    }

    private var today: Date { Calendar.current.startOfDay(for: .now) }

    private func date(for choice: StartChoice) -> Date? {
        let calendar = Calendar.current
        switch choice {
        case .today: return today
        case .tomorrow: return calendar.adding(days: 1, to: today)
        case .nextMonday: return calendar.adding(days: 7, to: calendar.startOfLearningWeek(for: today))
        case .other: return nil
        }
    }

    private var selectedChoice: StartChoice {
        if picksDate { return .other }
        guard let start = child.startDate else { return .today }
        let matching = StartChoice.allCases.first { choice in
            guard let date = date(for: choice) else { return false }
            return Calendar.current.isDate(date, inSameDayAs: start)
        }
        return matching ?? .other
    }

    private var startCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("When would you like to start?").cardTitle()
                Text("Nothing is planned before this day.")
                    .font(.footnote)
                    .foregroundStyle(Theme.systemGray)
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(StartChoice.allCases) { startButton($0) }
            }
            if selectedChoice == .other {
                DatePicker("Start on", selection: startDay, in: today..., displayedComponents: .date)
                    .font(.subheadline)
            }
            if let start = child.startDate {
                Text("Starts \(start.formatted(.dateTime.weekday(.wide).day().month(.wide)))")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Theme.obsidian)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .insetCard()
    }

    private func startButton(_ choice: StartChoice) -> some View {
        let isOn = selectedChoice == choice
        return Button {
            picksDate = choice == .other
            if let date = date(for: choice) { child.startDate = date }
        } label: {
            Text(choice.rawValue)
                .scaledFont(15, weight: .medium, maxScale: 1.3)
                .foregroundStyle(Theme.obsidian)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(isOn ? Theme.pink : Theme.surface, in: .rect(cornerRadius: 14))
                .roundedStroke(isOn ? Color.clear : Theme.cardBorder, cornerRadius: 14)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var startDay: Binding<Date> {
        Binding(get: { child.startDate ?? today },
                set: { child.startDate = Calendar.current.startOfDay(for: $0) })
    }

    // MARK: - Learning days

    private var daysCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Choose your learning days").cardTitle()
                Text("Tap the days that usually work")
                    .font(.footnote)
                    .foregroundStyle(Theme.systemGray)
            }
            HStack(spacing: 8) {
                ForEach(WeeklyPlan.dayNames, id: \.self) { dayButton($0) }
            }
            Text("\(child.learningDays.count) \(child.learningDays.count == 1 ? "day" : "days") selected")
                .font(.footnote)
                .foregroundStyle(Theme.systemGray)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .insetCard()
    }

    private func dayButton(_ day: String) -> some View {
        let isOn = child.learningDays.contains(day)
        let isWeekend = day == "Sat" || day == "Sun"
        let unselectedFill = isWeekend ? Theme.pillFill : Theme.surface
        return Button {
            if isOn { child.learningDays.remove(day) } else { child.learningDays.insert(day) }
        } label: {
            Text(day.prefix(1))
                .scaledFont(17, weight: .medium)
                .foregroundStyle(Theme.obsidian)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(isOn ? Theme.pink : unselectedFill, in: .rect(cornerRadius: 16))
                .roundedStroke(isOn ? Color.clear : Theme.cardBorder, cornerRadius: 16)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(day)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    // MARK: - Weekly total

    private var weeklySummary: some View {
        HStack(spacing: 12) {
            calendarBadge
            Text("\(weeklyHours == 1 ? "hour" : "hours") of learning across the week")
                .font(.subheadline)
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.pillFill, in: .rect(cornerRadius: 12))
    }

    private var calendarBadge: some View {
        Text("\(weeklyHours)")
            .scaledFont(12, weight: .bold)
            .foregroundStyle(Color.white)
            .frame(width: 26, height: 26)
            .background(Theme.buttonFill, in: .rect(cornerRadius: 6))
    }
}

// MARK: - StepperCard

/// A large number with plus and minus buttons, used to pick a count within a range.
struct StepperCard: View {
    let title: String
    let unit: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).cardTitle()
            Text("\(value)").scaledFont(56, weight: .bold)
            Text(unit).font(.footnote).foregroundStyle(Theme.systemGray)
            stepper.padding(.top, 8)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(color, in: .rect(cornerRadius: Theme.insetRadius))
    }

    private var stepper: some View {
        HStack(spacing: 0) {
            stepButton("minus", enabled: value > range.lowerBound) { value -= 1 }
            Rectangle().fill(Theme.cardBorder).frame(width: 1, height: 24)
            stepButton("plus", enabled: value < range.upperBound) { value += 1 }
        }
        .frame(minHeight: 52)
        .background(Capsule().fill(Theme.surface))
    }

    private func stepButton(_ symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .scaledFont(20)
                .foregroundStyle(enabled ? Theme.obsidian : Theme.checkBorder)
                .frame(maxWidth: .infinity, minHeight: 52)
        }
        .disabled(!enabled)
        .accessibilityLabel("\(symbol == "plus" ? "Increase" : "Decrease") \(title)")
    }
}
