import Foundation
import Observation

/// Whether the family joined the pilot, saved on the device. Nothing here is ever sent anywhere by itself.
@MainActor @Observable final class PilotStore {
    private(set) var enrollment: PilotEnrollment?
    /// Tests turn this off so nothing is written to disk.
    @ObservationIgnored private let persists: Bool
    private static let category = "pilot"
    private static let account = "local"

    init(persists: Bool = true) {
        self.persists = persists
        if persists { enrollment = LocalArchive.load(PilotEnrollment.self, category: Self.category, account: Self.account) }
    }

    /// Joins (or adds children to) the pilot.
    func join(childIDs: [UUID], on date: Date = .now) {
        var enrollment = self.enrollment ?? PilotEnrollment(joinedOn: date)
        var generator = SystemRandomNumberGenerator()
        for id in childIDs { enrollment.enroll(id, on: date, using: &generator) }
        set(enrollment)
    }

    /// Adds children who joined the family after the pilot started; does nothing outside the pilot.
    func includeNewChildren(_ childIDs: [UUID], on date: Date = .now) {
        guard let enrollment, childIDs.contains(where: { enrollment.member(for: $0) == nil }) else { return }
        join(childIDs: childIDs, on: date)
    }

    func remove(_ childID: UUID) {
        guard var enrollment, enrollment.member(for: childID) != nil else { return }
        enrollment.remove(childID)
        set(enrollment)
    }

    /// Leaves the pilot and forgets the pilot IDs. Files already sent are not affected.
    func leave() {
        enrollment = nil
        if persists { LocalArchive.remove(Self.category, account: Self.account) }
    }

    private func set(_ enrollment: PilotEnrollment) {
        self.enrollment = enrollment
        if persists { LocalArchive.save(enrollment, category: Self.category, account: Self.account) }
    }
}
