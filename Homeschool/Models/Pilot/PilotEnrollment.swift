import Foundation

/// A family's place in the Smart planning pilot. Background: phase 6 of `Docs/AdaptivePlanner-HybridPlan.md`.
///
/// Each child gets a random pilot ID, used in exports instead of the app's own child ID, and an arm: the smart plan
/// or the usual (rule-based) plan, so the two can be compared child by child. Arms are balanced within a family.
struct PilotEnrollment: Codable, Equatable {
    /// Bump when the consent text changes in a way families must agree to again.
    static let currentConsentVersion = 1

    enum Arm: String, Codable, CaseIterable {
        /// Smart planning (the adaptive planner), as for families outside the pilot.
        case adaptive
        /// The usual rule-based plan, for comparison.
        case rules
    }

    struct Member: Codable, Equatable {
        let pilotID: UUID
        let arm: Arm
        let joinedOn: Date
    }

    var joinedOn: Date
    var consentVersion = PilotEnrollment.currentConsentVersion
    /// By child ID (uuidString).
    private(set) var members: [String: Member] = [:]

    init(joinedOn: Date) {
        self.joinedOn = joinedOn
    }

    func member(for childID: UUID) -> Member? { members[childID.uuidString] }

    /// Adds a child, with the arm fewer children of this family have (a coin toss when they are level). A child
    /// already in the pilot keeps their arm.
    mutating func enroll(_ childID: UUID, on date: Date, using generator: inout some RandomNumberGenerator) {
        guard members[childID.uuidString] == nil else { return }
        let adaptive = members.values.filter { $0.arm == .adaptive }.count
        let rules = members.count - adaptive
        let arm: Arm
        if adaptive == rules {
            arm = Bool.random(using: &generator) ? .adaptive : .rules
        } else {
            arm = adaptive < rules ? .adaptive : .rules
        }
        members[childID.uuidString] = Member(pilotID: UUID(), arm: arm, joinedOn: date)
    }

    mutating func remove(_ childID: UUID) {
        members[childID.uuidString] = nil
    }
}
