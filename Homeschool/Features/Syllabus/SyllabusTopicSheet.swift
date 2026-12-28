import SwiftUI

/// A syllabus topic's page. It looks like a task's page, and can put the topic into the current week.
struct SyllabusTopicSheet: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    let topic: SyllabusTopic
    let subject: SyllabusSubject
    let childID: Child.ID
    /// Matches the subject's colour on the syllabus page it was opened from.
    let paletteIndex: Int

    @State private var showPlanner = false
    @State private var saveProblem: String?

    private var progress: SyllabusProgress { SyllabusProgress(plans: state.learningPlans(for: childID)) }
    private var status: SyllabusTopicStatus { progress.status(of: topic, subject: subject) }

    var body: some View {
        TaskDetailSheet(content: content, secondary: planButton, onToggle: toggle)
        .sheet(isPresented: $showPlanner) {
            if let week = state.currentWeek(for: childID) {
                // Today, or the nearest day of the week that is being planned.
                let date = max(week.weekStart, min(Calendar.current.startOfDay(for: .now), week.weekEnd))
                WeekTaskSheet(activity: newTask(on: date), week: week, isEditing: false) { add($0, to: week) }
            }
        }
        .messageAlert("The week changed", message: $saveProblem)
        .presentationDragIndicator(.visible)
        .onChange(of: state.child.id) { _, id in if id != childID { dismiss() } }
    }

    private var content: TaskDetailContent {
        let tasks = progress.activities(for: topic, subject: subject)
        let guide = ActivityGuide.suggested(for: tasks.first ?? newTask(on: .now))
        let status = status
        var content = TaskDetailContent(
            subject: subject.name, title: topic.title, paletteIndex: paletteIndex,
            detail: subject.chapters.first { $0.topics.contains(topic) }?.numberedTitle,
            isDone: status == .completed, statusText: status.rawValue, statusSymbol: status.symbol,
            minutes: tasks.first?.minutes, helpMinutes: tasks.first?.helpMinutes,
            overview: guide.overview, steps: guide.steps, materials: guide.materials,
            link: URL(string: topic.sourceURL))
        content.useOwn(steps: tasks.map { TaskDetailContent.lines(of: $0.smallSteps) }.first { !$0.isEmpty } ?? [],
                       notes: tasks.map(\.notes).first { !$0.isBlank } ?? "")
        return content
    }

    private var planButton: TaskDetailAction {
        let title = switch status {
        case .notStarted: "Plan this topic"
        case .planned: "Planned this week"
        case .completed: "Practise again"
        }
        let isPlanned = status == .planned
        return TaskDetailAction(title: title, systemImage: isPlanned ? "calendar.badge.checkmark" : "plus", isDisabled: isPlanned) {
            state.prepareHomeWeek(for: childID)
            showPlanner = true
        }
    }

    private func newTask(on date: Date) -> WeekActivity {
        WeekActivity(title: topic.title, subject: subject.name, date: date, syllabusTopicID: topic.id)
    }

    private func toggle() {
        _ = state.setSyllabusTopicCompleted(topic, subject: subject, completed: status != .completed, for: childID)
    }

    /// Saves a new task, unless another child or a new week took over while the form was open.
    private func add(_ activity: WeekActivity, to week: WeeklyPlan) {
        guard state.child.id == childID, var latest = state.currentWeek(for: childID), latest.weekStart == week.weekStart else {
            saveProblem = "Open the planner again to add this topic to the current week."
            return
        }
        latest.add(activity)
        state.saveWeek(latest, for: childID)
    }
}
