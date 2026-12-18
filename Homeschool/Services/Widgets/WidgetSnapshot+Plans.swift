import Foundation

extension WidgetSnapshot {
    /// The widget view of each child's current week: every day of the week with its tasks in Home's order.
    static func make(children: [Homeschool.Child], plans: [String: WeeklyPlan], selectedChildID: UUID?,
                     calendar: Calendar = .current) -> WidgetSnapshot {
        let entries = children.compactMap { child -> WidgetSnapshot.Child? in
            guard let plan = plans[child.id.uuidString] else { return nil }
            var days: [String: [Task]] = [:]
            for name in WeeklyPlan.dayNames {
                let date = plan.date(for: name)
                let activities = plan.activities(on: name)
                guard !activities.isEmpty else { continue }
                // Home's order and colours; tasks for a subject the child doesn't take keep the first colour.
                let home = LearningProgress(plan: plan, selectedSubjects: child.subjectNames).homeTasks(on: date)
                let tint = Dictionary(home.map { ($0.id, $0.subjectIndex % SubjectCardPalette.all.count) },
                                      uniquingKeysWith: { first, _ in first })
                let ordered = home.map(\.activity) + activities.filter { tint[$0.id] == nil }
                days[dayKey(date, calendar: calendar)] = ordered.map { task in
                    Task(id: task.id, title: task.title, subject: task.subject,
                         symbol: SubjectCardPalette.symbol(for: task.subject), minutes: task.minutes,
                         isDone: task.isDone, isRevision: task.isRevision, tint: tint[task.id] ?? 0)
                }
            }
            return WidgetSnapshot.Child(id: child.id, name: child.displayName, examDate: child.examDate,
                                        daysOff: plan.offDays.map { dayKey(plan.date(for: $0), calendar: calendar) }.sorted(),
                                        days: days)
        }
        return WidgetSnapshot(children: entries, selectedChildID: selectedChildID)
    }

    /// Upcoming gatherings for the Gatherings widget: the family's own first, then the rest, soonest first.
    static func events(_ events: [Homeschool.Event], saved: Set<String>, registered: Set<Homeschool.Event.ID>,
                       now: Date = .now, limit: Int = 8) -> [Event] {
        let upcoming = events.filter { $0.end > now }.map { event in
            Event(id: event.storageKey, title: event.title, start: event.start, end: event.end,
                  place: event.mode == .online ? "Online" : event.locality, symbol: event.symbol,
                  isGoing: event.isRegistered || registered.contains(event.id),
                  isSaved: saved.contains(event.storageKey), isHosting: event.isHostedByMe)
        }
        let mine = upcoming.filter { $0.isGoing || $0.isHosting || $0.isSaved }
        let others = upcoming.filter { !($0.isGoing || $0.isHosting || $0.isSaved) }
        return Array((mine.sorted { $0.start < $1.start } + others.sorted { $0.start < $1.start }).prefix(limit))
    }

    /// Recent chats for the Chats widget, as the chat list orders them. Locked and blocked chats never show.
    static func chats(_ threads: [ChatThread], limit: Int = 8) -> [Chat] {
        threads.filter { !$0.isLocked && !$0.isBlocked }.prefix(limit).map { thread in
            Chat(id: thread.id, title: thread.title, initials: thread.initials, isGroup: thread.isGroup,
                 preview: thread.preview, lastDate: thread.messages.last?.date,
                 unread: thread.hasUnread ? max(1, thread.unreadCount) : 0, isMuted: thread.isMuted,
                 isPinned: thread.isPinned)
        }
    }
}
