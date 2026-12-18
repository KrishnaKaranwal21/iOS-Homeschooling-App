import Foundation

/// The anonymised file a pilot family sends to the Learnook team themselves (for example by email). Read by
/// `MLBackend/src/learnook_ml/pilot.py`; change both together.
///
/// It holds, per child: a random pilot ID (never the app's child ID), the plan arm, level, hours, help hours,
/// learning days, subjects, days to the exam, and the learning log with the child ID replaced by the pilot ID.
/// It never holds names, dates of birth, interests, photos, chats, the family's account, or anything the family
/// typed (titles, steps and notes are not in the log).
struct PilotExport: Encodable {
    static let format = "learnook-pilot"
    static let version = 1

    struct ChildRecord: Encodable {
        let pilotID: UUID
        let arm: PilotEnrollment.Arm
        let joinedOn: String
        let level: String
        let hoursPerDay: Int
        let supportHours: Int
        let learningDays: [String]
        let subjects: [String]
        /// Counted from the day of the export; nil without an exam date.
        let daysUntilExam: Int?
        let events: [LearningEvent]
    }

    let format = PilotExport.format
    let version = PilotExport.version
    let consentVersion: Int
    let appVersion: String
    /// Local day, "yyyy-MM-dd".
    let exportedOn: String
    /// When off, every child gets the usual plan whatever their arm.
    let smartPlanning: Bool
    let askAfterTicking: Bool
    let children: [ChildRecord]

    /// Only children in the pilot are included.
    static func make(children: [Child], enrollment: PilotEnrollment, events: (UUID) -> [LearningEvent],
                     smartPlanning: Bool, askAfterTicking: Bool, appVersion: String, now: Date = .now) -> PilotExport {
        let records = children.compactMap { child -> ChildRecord? in
            guard let member = enrollment.member(for: child.id) else { return nil }
            let subjects = Array(Set(child.subjectNames + NIOSSyllabus.selectedSubjects(for: child).map(\.name))).sorted()
            return ChildRecord(
                pilotID: member.pilotID, arm: member.arm, joinedOn: LearningEvent.day(member.joinedOn),
                level: NIOSSyllabus.canonicalLevel(child.level) ?? child.level, hoursPerDay: child.hoursPerDay, supportHours: child.supportHours,
                learningDays: WeeklyPlan.dayNames.filter(child.learningDays.contains), subjects: subjects,
                daysUntilExam: RevisionSchedule.daysUntilExam(child, from: now),
                events: events(child.id).map { event in
                    var copy = event
                    copy.childID = member.pilotID
                    return copy
                })
        }
        return PilotExport(consentVersion: enrollment.consentVersion, appVersion: appVersion,
                           exportedOn: LearningEvent.day(now), smartPlanning: smartPlanning,
                           askAfterTicking: askAfterTicking, children: records)
    }

    /// JSON with the learning log's own date format (RFC 3339 with the local offset).
    func data() throws -> Data {
        let encoder = LearningEventLog.encoder
        let previous = encoder.outputFormatting
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        defer { encoder.outputFormatting = previous }
        return try encoder.encode(self)
    }
}
