import Foundation

/// The Smart planning pilot: joining, leaving, which plan each child gets, and the file the family sends.
extension AppState {
    /// The smart (adaptive) plan for this child: Smart planning is on and, in the pilot, the child is not in the
    /// comparison group that keeps the usual plan.
    func usesAdaptivePlanning(_ childID: Child.ID) -> Bool {
        preferences.smartPlanning && pilot.enrollment?.member(for: childID)?.arm != .rules
    }

    /// Joins the pilot with every child. A child given the usual plan has the rest of this week re-planned by the
    /// rules at once (completed and family tasks stay), so the comparison starts cleanly.
    func joinPilot(today: Date = .now) {
        pilot.join(childIDs: children.map(\.id), on: today)
        for child in children {
            let key = child.id.uuidString
            if pilot.enrollment?.member(for: child.id)?.arm == .rules, let week = weeklyPlans[key] {
                let completed = Set(learningPlans(for: child.id).flatMap(\.activities).filter(\.isDone)
                    .compactMap(\.syllabusTopicID))
                saveWeek(week.reconciled(with: child, completedTopicIDs: completed, engine: RuleBasedPlanEngine()),
                         for: child.id, cause: .planner)
            }
            prepareHomeWeek(for: child.id, today: today)
        }
    }

    /// Leaves the pilot; every child goes back to the family's Smart planning setting. Pilot files still on the
    /// phone are deleted too.
    func leavePilot() {
        pilot.leave()
        let folder = FileManager.default.temporaryDirectory
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        for file in files where file.lastPathComponent.hasPrefix("learnook-pilot-") {
            try? FileManager.default.removeItem(at: file)
        }
    }

    /// Writes the anonymised pilot file to a temporary folder and returns where, for the share sheet.
    func writePilotExport(now: Date = .now) throws -> URL? {
        guard let enrollment = pilot.enrollment else { return nil }
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let export = PilotExport.make(children: children, enrollment: enrollment, events: learningEvents.events(for:),
                                      smartPlanning: preferences.smartPlanning,
                                      askAfterTicking: preferences.askAfterTicking, appVersion: version, now: now)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("learnook-pilot-\(LearningEvent.day(now)).json")
        try export.data().write(to: url, options: [.atomic, .completeFileProtection])
        return url
    }
}
