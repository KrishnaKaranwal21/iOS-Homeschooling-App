import Foundation
import XCTest
@testable import Homeschool

/// Phase 3: on-device wording. The model itself is not called here (it may be missing on the test machine);
/// a fake writer stands in, and the checks, caching, fallbacks and prompts are tested.
@MainActor
final class LanguageTests: XCTestCase {
    private let child = PlanFixtures.levelC

    private func mathsTask(in plan: WeeklyPlan) -> WeekActivity {
        plan.activities.first { $0.subject == "Mathematics" && $0.syllabusTopicID != nil }!
    }

    private func request() -> TopicGuideRequest {
        TopicGuideRequest(activity: mathsTask(in: WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday)), child: child)!
    }

    private let steps = ["Look around the kitchen for things that come in equal groups.",
                         "Try three small examples with counters and say what you notice.",
                         "Tell someone at home one thing you learnt and one question you have."]

    // MARK: - Requests and prompts

    func testRequestsOnlyForVerifiedTopicsWithoutFamilySteps() {
        let plan = WeeklyPlan.firstWeek(for: PlanFixtures.levelCSourceOnly, now: PlanFixtures.wednesday)
        let generic = plan.activities.first { $0.syllabusTopicID == nil }!
        expect(TopicGuideRequest(activity: generic, child: PlanFixtures.levelCSourceOnly) == nil,
               "Subjects without a verified outline keep the built-in text")
        var own = mathsTask(in: WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday))
        own.smallSteps = "Our own first step"
        expect(TopicGuideRequest(activity: own, child: child) == nil, "The family's own steps always win")
    }

    func testPromptCarriesSyllabusFactsButNoName() {
        let request = request()
        let prompt = TopicGuideGenerator.guidePrompt(request)
        expect(prompt.contains(request.topicTitle) && prompt.contains("Mathematics"), "The topic and subject are given")
        expect(!prompt.contains(child.name), "The child's name is never sent to the model")
        expect(!request.otherTopicTitles.contains(request.topicTitle), "The topic itself is not forbidden")
        expect(!request.cacheKey.contains("2026"), "Guides are per topic, not per day")
    }

    // MARK: - Checks

    func testGuideChecks() {
        let request = request()
        let good = TopicGuide.checked(childTitle: "Finding factors at home", overview: "Explore \(request.topicTitle.lowercased()) using things at home.",
                                      steps: steps, materials: "Counters, paper and the NIOS lesson.", for: request)
        expect(good != nil, "A guide inside the rules is kept")
        expect(TopicGuide.checked(childTitle: "Factors", overview: "Explore equal groups with things at home today.",
                                  steps: Array(steps.prefix(2)), materials: "Counters.", for: request) == nil,
               "Exactly three steps")
        expect(TopicGuide.checked(childTitle: "Factors", overview: "Read more at https://example.com about this topic.",
                                  steps: steps, materials: "Counters.", for: request) == nil, "No links")
        expect(TopicGuide.checked(childTitle: "Number fun", overview: "We will look at how numbers link to each other.",
                                  steps: steps, materials: "Counters.", for: request) == nil,
               "A guide that never names its topic is rejected")
        if let other = request.otherTopicTitles.first {
            expect(TopicGuide.checked(childTitle: "Factors", overview: "First explore \(other) and then come back here.",
                                      steps: steps, materials: "Counters.", for: request) == nil,
                   "No other topic of the subject")
        }
    }

    // MARK: - Store

    func testStoreWritesOnceAndFallsBackQuietly() async {
        let store = GeneratedTextStore(persists: false)
        var calls = 0
        store.isModelAvailable = { true }
        store.writeGuide = { request in
            calls += 1
            return TopicGuide.checked(childTitle: "Finding factors", overview: "Explore \(request.topicTitle) with things you find at home.",
                                      steps: self.steps, materials: "Counters and paper.", for: request)
        }
        let request = request()
        await store.prepare([request, request])
        await store.prepare([request])
        expect(store.guide(for: request) != nil && calls == 1, "Each topic is written once")

        let offline = GeneratedTextStore(persists: false)
        offline.isModelAvailable = { false }
        offline.writeGuide = { _ in XCTFail("The model is not called when unavailable"); return nil }
        await offline.prepare([request])
        expect(offline.guide(for: request) == nil, "No model: the built-in text stays")

        let refusing = GeneratedTextStore(persists: false)
        var refusals = 0
        refusing.isModelAvailable = { true }
        refusing.writeGuide = { _ in refusals += 1; return nil }
        await refusing.prepare([request])
        await refusing.prepare([request])
        expect(refusals == 1, "A refusal is not retried on every screen")
    }

    func testTaskPageUsesTheWrittenGuide() {
        var task = mathsTask(in: WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday))
        let guide = TopicGuide(childTitle: "Finding factors", overview: "Explore equal groups at home.", steps: steps,
                               materials: "Counters.")
        let content = TaskDetailContent(activity: task, paletteIndex: 0, written: guide)
        expect(content.overview == guide.overview && content.steps == steps, "The written guide replaces the built-in one")
        expect(content.detail == "Finding factors" && content.guideSource != nil, "It shows its friendly title and where it came from")
        task.smallSteps = "Our step"
        expect(TaskDetailContent(activity: task, paletteIndex: 0, written: guide).steps == ["Our step"],
               "The family's own steps still win")
        expect(TaskDetailContent(activity: task, paletteIndex: 0).guideSource == nil, "Built-in text has no label")
    }

    // MARK: - Plan note

    func testPlanNoteFactsAndNumberCheck() throws {
        expect(PlanNoteFacts.make(child: child, plan: WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday),
                                  profile: LearnerProfile(events: [])) == nil, "No note during cold start")

        let run = Simulation.run(child: child, archetype: .slow, weeks: 3, seed: 5)
        let monday = Simulation.start.addingTimeInterval(21 * 86_400 + 9 * 3600)
        let profile = LearnerProfile(events: run.events, now: monday)
        let plan = WeeklyPlan.firstWeek(for: child, now: monday, completedTopicIDs: run.completedTopics,
                                        engine: AdaptivePlanEngine(profile: profile, today: monday))
        let facts = try XCTUnwrap(PlanNoteFacts.make(child: child, plan: plan, profile: profile, today: monday))
        expect(facts.plainText.contains("planned instead of 4h"), "A lighter day is explained: \(facts.plainText)")
        expect(!facts.plainText.contains(child.name) || facts.plainText.contains("usually"), "Written for the parent")
        expect(facts.accepts(facts.plainText), "The plain text passes its own check")
        expect(!facts.accepts("Maya will finish 99 topics this week."), "Invented numbers are rejected")
    }
}
