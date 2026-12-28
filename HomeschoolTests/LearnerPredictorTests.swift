import Foundation
import XCTest
@testable import Homeschool

/// The Core ML model that predicts whether a task gets finished and how long it takes, and its inputs.
@MainActor
final class LearnerPredictorTests: XCTestCase {
    private struct Fixture: Decodable {
        struct Query: Decodable {
            struct Profile: Decodable {
                let resolvedTasks: Int
                let historyDays: Int
                let preferredHour: Int?
                let hasEnoughHistory: Bool
                let hardTopicIDs: [String]
            }
            let now: Date
            let subject: String
            let day: String
            let plannedMinutes: Int
            let helpMinutes: Int
            let dayTasks: Int
            let dayMinutes: Int
            let isRevision: Bool?
            let examDate: String?
            let expected: [String: Double]
            let expectedProfile: Profile
        }
        let timeZone: String
        let featureNames: [String]
        let events: [LearningEvent]
        let queries: [Query]
    }

    /// The same file the Python tests read (MLBackend/tests/fixtures), written by make_learner_fixture.py.
    private func fixture() throws -> Fixture {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("MLBackend/tests/fixtures/learner_features.json")
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(Fixture.self, from: Data(contentsOf: url))
    }

    func testFeaturesMatchThePythonCopy() throws {
        let fixture = try fixture()
        XCTAssertEqual(fixture.featureNames, LearnerFeatures.names, "Same inputs, same order")
        XCTAssertEqual(fixture.timeZone, "+05:30")
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 5 * 3600 + 1800))

        for query in fixture.queries {
            let events = fixture.events.filter { $0.occurredAt < query.now }
            let profile = LearnerProfile(events: events, now: query.now, calendar: calendar)
            let date = try XCTUnwrap(LearnerProfile.date(query.day, calendar: calendar))
            let features = LearnerFeatures(
                profile: profile, subject: query.subject, date: date, plannedMinutes: query.plannedMinutes,
                helpMinutes: query.helpMinutes, dayTasks: query.dayTasks, dayMinutes: query.dayMinutes,
                examDate: query.examDate.flatMap { LearnerProfile.date($0, calendar: calendar) },
                isRevision: query.isRevision ?? false, calendar: calendar)
            for (name, value) in zip(LearnerFeatures.names, features.values) {
                let expected = try XCTUnwrap(query.expected[name])
                XCTAssertEqual(value, expected, accuracy: 1e-9, "\(query.now) \(name)")
            }
            let expectedProfile = query.expectedProfile
            XCTAssertEqual(profile.resolvedTasks, expectedProfile.resolvedTasks)
            XCTAssertEqual(profile.historyDays, expectedProfile.historyDays)
            XCTAssertEqual(profile.preferredHour, expectedProfile.preferredHour)
            XCTAssertEqual(profile.hasEnoughHistory, expectedProfile.hasEnoughHistory)
            XCTAssertEqual(profile.hardTopicIDs, Set(expectedProfile.hardTopicIDs))
        }
    }

    func testTheBundledModelLoadsAndAnswersSensibly() throws {
        let predictor = try XCTUnwrap(LearnerPredictor.shared, "LearnerOutcomes.mlmodel is in the app")
        func features(completion: Double, minutes: Double, dayMinutes: Double) -> LearnerFeatures {
            LearnerFeatures(plannedMinutes: minutes, helpMinutes: 0, weekday: 1, dayTasks: 4, dayMinutes: dayMinutes,
                            subjectCompletion: completion, overallCompletion: completion, recentCompletion: completion,
                            subjectPace: 1, weekdayFinishShare: completion, subjectHardShare: 0, resolvedTasks: 60,
                            daysUntilExam: Double(LearnerFeatures.noExamDays))
        }
        let keen = try XCTUnwrap(predictor.modelOutcome(for: features(completion: 0.95, minutes: 30, dayMinutes: 120)))
        let struggling = try XCTUnwrap(predictor.modelOutcome(for: features(completion: 0.3, minutes: 30, dayMinutes: 120)))
        for outcome in [keen, struggling] {
            expect((0...1).contains(outcome.completion), "A probability")
            expect((0.5...2).contains(outcome.pace), "A plausible pace (\(outcome.pace))")
        }
        expect(keen.completion > struggling.completion + 0.2,
               "A child who finishes most tasks is more likely to finish the next (\(keen.completion) vs \(struggling.completion))")
        let long = try XCTUnwrap(predictor.modelOutcome(for: features(completion: 0.6, minutes: 60, dayMinutes: 300)))
        let short = try XCTUnwrap(predictor.modelOutcome(for: features(completion: 0.6, minutes: 20, dayMinutes: 100)))
        expect(short.completion > long.completion, "Short tasks on light days are finished more often")
    }

    /// The model was trained with revision tasks and with children who avoid one subject.
    func testTheModelKnowsRevisionAndAvoidedSubjects() throws {
        let predictor = try XCTUnwrap(LearnerPredictor.shared)
        func features(subject: Double, revision: Bool) -> LearnerFeatures {
            LearnerFeatures(plannedMinutes: 30, helpMinutes: 0, weekday: 1, dayTasks: 5, dayMinutes: 180,
                            subjectCompletion: subject, overallCompletion: 0.8, recentCompletion: 0.78,
                            subjectPace: 1, weekdayFinishShare: 0.8, subjectHardShare: 0, resolvedTasks: 60,
                            daysUntilExam: Double(LearnerFeatures.noExamDays), isRevision: revision ? 1 : 0)
        }
        let avoided = try XCTUnwrap(predictor.modelOutcome(for: features(subject: 0.13, revision: false)))
        expect(avoided.completion < 0.45,
               "A subject the child keeps skipping, while doing the rest, is rated unlikely (\(avoided.completion))")
        let usual = try XCTUnwrap(predictor.modelOutcome(for: features(subject: 0.8, revision: false)))
        let revision = try XCTUnwrap(predictor.modelOutcome(for: features(subject: 0.8, revision: true)))
        expect(revision.completion > usual.completion, "Revision is finished more often (\(revision.completion) vs \(usual.completion))")
        expect(revision.pace < usual.pace, "and quicker (\(revision.pace) vs \(usual.pace))")
    }

    func testTheOwnRecordSetsTheTimeUntilThereIsEnoughHistory() {
        let model = LearnerPredictor.Outcome(completion: 0.8, pace: 1.3)
        let ownRecord = LearnerPredictor.Outcome(completion: 0.6, pace: 1.0)
        let early = LearnerPredictor.blend(model: model, ownRecord: ownRecord, resolvedTasks: PlanningConfig.minimumResolvedTasks - 1)
        let later = LearnerPredictor.blend(model: model, ownRecord: ownRecord, resolvedTasks: PlanningConfig.minimumResolvedTasks)
        expect(early == LearnerPredictor.Outcome(completion: 0.8, pace: 1.0), "Before cold start ends, time comes from the profile")
        expect(later == model, "After it, both come from the model")
        expect(LearnerPredictor.blend(model: nil, ownRecord: ownRecord, resolvedTasks: 100) == ownRecord, "No model: the profile alone")
    }
}
