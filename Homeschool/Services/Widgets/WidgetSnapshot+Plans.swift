import Foundation

/// Fills the widget snapshot from the app's own data.
extension WidgetSnapshot {
    /// The most gatherings or chats a snapshot holds, which is enough for the largest widget.
    private static let longestList = 8

    // MARK: - Children and tasks

    /// Each child's current week. Children without a plan are left out.
    static func make(children: [Homeschool.Child], plans: [String: WeeklyPlan], selectedChildID: UUID?) -> WidgetSnapshot {
        let entries = children.compactMap { child in
            plans[child.id.uuidString].map { entry(for: child, plan: $0) }
        }
        return WidgetSnapshot(children: entries, selectedChildID: selectedChildID)
    }

    private static func entry(for child: Homeschool.Child, plan: WeeklyPlan) -> Child {
        var days: [String: [Task]] = [:]
        for day in WeeklyPlan.dayNames where !plan.activities(on: day).isEmpty {
            days[plan.date(for: day).dayKey()] = tasks(on: day, in: plan, for: child)
        }
        return Child(id: child.id, name: child.displayName, examDate: child.examDate,
                     daysOff: plan.offDays.map { plan.date(for: $0).dayKey() }.sorted(), days: days)
    }

    /// The day's tasks in Home's order and colours. Tasks for a subject the child doesn't take come last, in the first colour.
    private static func tasks(on day: String, in plan: WeeklyPlan, for child: Homeschool.Child) -> [Task] {
        let homeTasks = LearningProgress(plan: plan, selectedSubjects: child.subjectNames).homeTasks(on: plan.date(for: day))
        let homeIDs = Set(homeTasks.map(\.id))
        let otherTasks = plan.activities(on: day).filter { !homeIDs.contains($0.id) }
        return homeTasks.map { task($0.activity, tint: $0.subjectIndex % SubjectCardPalette.all.count) }
            + otherTasks.map { task($0, tint: 0) }
    }

    private static func task(_ activity: WeekActivity, tint: Int) -> Task {
        Task(id: activity.id, title: activity.title, subject: activity.subject,
             symbol: SubjectCardPalette.symbol(for: activity.subject), minutes: activity.minutes,
             isDone: activity.isDone, isRevision: activity.isRevision, tint: tint)
    }

    // MARK: - Gatherings

    /// Upcoming gatherings: the family's own first, then the others, each with the soonest first.
    static func events(_ events: [Homeschool.Event], saved: Set<String>, registered: Set<Homeschool.Event.ID>,
                       now: Date = .now) -> [Event] {
        let upcoming = events.filter { $0.end > now }.sorted { $0.start < $1.start }.map { event in
            Event(id: event.storageKey, title: event.title, start: event.start, end: event.end,
                  place: event.mode == .online ? "Online" : event.locality, symbol: event.symbol,
                  isGoing: event.isRegistered || registered.contains(event.id),
                  isSaved: saved.contains(event.storageKey), isHosting: event.isHostedByMe)
        }
        func isOwn(_ event: Event) -> Bool { event.isGoing || event.isHosting || event.isSaved }
        return Array((upcoming.filter(isOwn) + upcoming.filter { !isOwn($0) }).prefix(longestList))
    }

    // MARK: - Chats

    /// Recent chats as the chat list orders them. Locked and blocked chats never show.
    static func chats(_ threads: [ChatThread]) -> [Chat] {
        threads.filter { !$0.isLocked && !$0.isBlocked }.prefix(longestList).map { thread in
            Chat(id: thread.id, title: thread.title, initials: thread.initials, isGroup: thread.isGroup,
                 preview: thread.preview, lastDate: thread.messages.last?.date,
                 unread: thread.hasUnread ? max(1, thread.unreadCount) : 0, isMuted: thread.isMuted,
                 isPinned: thread.isPinned)
        }
    }
}
