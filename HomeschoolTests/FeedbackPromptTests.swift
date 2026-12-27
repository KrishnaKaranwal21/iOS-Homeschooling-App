import Foundation
import XCTest
@testable import Homeschool

/// "How did it go?" right after ticking.
@MainActor
final class FeedbackPromptTests: XCTestCase {
    func testOnlyFinishedTasksWithoutBothAnswersAreAsked() {
        var task = WeekActivity(title: "Tall Trees", subject: "English", date: PlanFixtures.wednesday)
        expect(!task.needsFeedback, "A task still to do is not asked about")
        task.setCompleted(true)
        expect(task.needsFeedback, "A task just ticked is asked about")
        task.timeTaken = .aboutRight
        expect(task.needsFeedback, "One answer still leaves the other to ask")
        task.difficulty = .hard
        expect(!task.needsFeedback, "Both answered: not asked again")
        task.setCompleted(false)
        task.setCompleted(true)
        expect(task.needsFeedback, "Undoing clears the answers, so ticking again asks again")
    }

    func testAskingIsOnByDefaultAndRemembered() throws {
        let name = "FeedbackPromptTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let preferences = AppPreferences(defaults: defaults)
        expect(preferences.askAfterTicking, "On by default")
        preferences.askAfterTicking = false
        expect(!AppPreferences(defaults: defaults).askAfterTicking, "Turning it off is remembered")
    }
}
