import SwiftUI
import UserNotifications

/// A child's NIOS exams, made to sit inside a card: registered or not, the last date for the level, a reminder switch,
/// and the first day of the exams.
struct ExamRows: View {
    let child: Child
    @Environment(AppState.self) private var state
    @Environment(\.openURL) private var openURL
    /// What the family allowed in iOS.
    @State private var permission: UNAuthorizationStatus = .notDetermined

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let window = child.examWindow {
                registeredToggle(for: window)
                if !child.isExamRegistered {
                    lastDate(of: window)
                    Button { openURL(ExamCalendar.noticeURL) } label: {
                        Label("Check the NIOS notice", systemImage: "arrow.up.right.square")
                    }
                    reminderToggle
                }
            } else {
                Label {
                    Text(ExamCalendar.obeNote).font(.subheadline)
                } icon: {
                    Image(systemName: "info.circle")
                }
            }
            examDateRow
        }
        .tint(Theme.tabSelected)
        .task { permission = await AppNotifications.authorizationStatus() }
    }

    /// Changes this child and saves it.
    private func update(_ change: (inout Child) -> Void) {
        var changed = child
        change(&changed)
        state.updateChild(changed)
    }

    // MARK: - Registering

    private func registeredToggle(for window: ExamWindow) -> some View {
        Toggle(isOn: Binding(get: { child.isExamRegistered },
                             set: { isOn in update { $0.examRegisteredSession = isOn ? window.id : nil } })) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Registered for exams")
                Text(window.session)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func lastDate(of window: ExamWindow) -> some View {
        let days = Calendar.current.wholeDays(from: .now, to: window.lastDate)
        return LabeledContent {
            VStack(alignment: .trailing, spacing: 2) {
                Text(window.lastDate.formatted(date: .abbreviated, time: .omitted))
                Text(closingText(days: days) + (window.isConfirmed ? "" : " · expected"))
                    .font(.footnote)
                    .foregroundStyle(days <= 7 ? .red : days <= 30 ? .orange : .secondary)
            }
        } label: {
            Text("Last date to register")
        }
    }

    private func closingText(days: Int) -> String {
        switch days {
        case 0: "Closes today"
        case 1: "Closes tomorrow"
        default: "\(days) days left"
        }
    }

    // MARK: - Reminder

    @ViewBuilder
    private var reminderToggle: some View {
        Toggle("Remind me", isOn: Binding(get: { child.examRemindersOn && permission != .denied }, set: setReminders))
        if permission == .denied {
            Button("Notifications are off. Open Settings") { openURL(AppInfo.settingsURL) }
                .font(.footnote)
        }
    }

    /// Turning reminders on asks iOS for permission first, and stays off without it.
    private func setReminders(_ isOn: Bool) {
        guard isOn else {
            update { $0.examRemindersOn = false }
            return
        }
        Task {
            let isAllowed = await AppNotifications.requestAuthorization()
            permission = await AppNotifications.authorizationStatus()
            update { $0.examRemindersOn = isAllowed }
        }
    }

    // MARK: - Exam date

    /// The first exam day, entered by the family for every level. The planner uses it to shift towards revision.
    @ViewBuilder
    private var examDateRow: some View {
        let today = Calendar.current.startOfDay(for: .now)
        if let examDate = child.examDate {
            let days = Calendar.current.wholeDays(from: .now, to: examDate)
            DatePicker(selection: Binding(get: { examDate }, set: { date in update { $0.examDate = date } }),
                       in: today..., displayedComponents: .date) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Exams start")
                    Text(startText(days: days))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            Button("Remove exam date", role: .destructive) { update { $0.examDate = nil } }
                .font(.footnote)
        } else {
            Button {
                update { $0.examDate = Calendar.current.adding(days: 90, to: today) }
            } label: {
                Label("Add exam start date", systemImage: "calendar.badge.plus")
            }
            Text("Check your NIOS date sheet or agency. The plan uses it to add revision as exams get closer.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private func startText(days: Int) -> String {
        switch days {
        case ..<0: "Started \(-days) \(-days == 1 ? "day" : "days") ago"
        case 0: "Today"
        case 1: "Tomorrow"
        default: "\(days) days away"
        }
    }
}
