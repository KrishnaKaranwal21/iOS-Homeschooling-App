import Foundation
import XCTest
@testable import Homeschool

/// When the syllabus clearly can't be finished before the exam, the parent is told and offered the next session.
@MainActor
final class ExamReadinessTests: XCTestCase {
    private let today = PlanFixtures.wednesday

    private func child(examIn days: Int) -> Child {
        var child = PlanFixtures.grade10
        child.examDate = Calendar.current.date(byAdding: .day, value: days, to: today)
        return child
    }

    private func totalTopics(_ child: Child) -> Int {
        Set(NIOSSyllabus.selectedSubjects(for: child).flatMap(\.planningTopics).map(\.id)).count
    }

    func testAnExamTooSoonSuggestsTheNextSession() throws {
        let child = child(examIn: 60)
        let week = WeeklyPlan.firstWeek(for: child, now: today)
        let estimate = try XCTUnwrap(ExamReadiness.estimate(child: child, plans: [week], currentWeek: week,
                                                            historyDays: 0, today: today))
        XCTAssertEqual(estimate.topicsLeft, totalTopics(child), "Nothing finished yet")
        expect(estimate.topicsPerWeek > 0, "Pace comes from the plan while there is no history")
        XCTAssertEqual(estimate.topicsThatFit, Int((estimate.topicsPerWeek * 39 / 7).rounded(.down)),
                       "Three weeks before the exam are kept for revision")
        expect(estimate.isTooSoon, "\(estimate.topicsLeft) topics can't be learned in about 5 weeks")
        let insight = try XCTUnwrap(ExamReadiness.insight(for: child, estimate: estimate))
        XCTAssertEqual(insight.kind, .examTooSoon)
        expect(insight.title.contains("Riya"), "Speaks to the parent about the child")
        expect(insight.message.contains("April–May 2027"), "Exam on 14 February → next session April–May 2027: \(insight.message)")
        expect(insight.message.contains("topics left"), insight.message)
    }

    func testPlentyOfTimeSaysNothing() throws {
        let child = child(examIn: 700)
        let week = WeeklyPlan.firstWeek(for: child, now: today)
        let estimate = try XCTUnwrap(ExamReadiness.estimate(child: child, plans: [week], currentWeek: week,
                                                            historyDays: 0, today: today))
        expect(!estimate.isTooSoon, "\(estimate.topicsLeft) topics, \(estimate.topicsThatFit) fit")
        XCTAssertNil(ExamReadiness.insight(for: child, estimate: estimate))
    }

    func testNoExamDateOrPassedExamOrNothingLeftSaysNothing() {
        var noDate = PlanFixtures.grade10
        noDate.examDate = nil
        let week = WeeklyPlan.firstWeek(for: noDate, now: today)
        XCTAssertNil(ExamReadiness.estimate(child: noDate, plans: [week], currentWeek: week, historyDays: 0, today: today))
        let passed = child(examIn: -3)
        XCTAssertNil(ExamReadiness.estimate(child: passed, plans: [week], currentWeek: week, historyDays: 0, today: today))

        // Every topic finished.
        let soon = child(examIn: 30)
        let topics = NIOSSyllabus.selectedSubjects(for: soon).flatMap(\.planningTopics)
        var all = week
        all.activities = topics.map { topic in
            var task = WeekActivity(title: topic.title, subject: "Mathematics", date: week.weekStart, minutes: 30, helpMinutes: 0)
            task.syllabusTopicID = topic.id
            task.isDone = true
            return task
        }
        XCTAssertNil(ExamReadiness.estimate(child: soon, plans: [all], currentWeek: all, historyDays: 30, today: today))
    }

    func testRealPaceCountsTopicsFinishedLately() throws {
        let child = child(examIn: 21 + 70)
        let topics = NIOSSyllabus.selectedSubjects(for: child).flatMap(\.planningTopics)
        var plan = WeeklyPlan.firstWeek(for: child, now: today)
        // 20 topics in the last 28 days = 5 a week; revision of a finished topic doesn't count again.
        plan.activities = topics.prefix(20).enumerated().map { index, topic in
            var task = WeekActivity(title: topic.title, subject: "Mathematics",
                                    date: Calendar.current.date(byAdding: .day, value: -(index + 1), to: today)!,
                                    minutes: 30, helpMinutes: 0)
            task.syllabusTopicID = topic.id
            task.isDone = true
            return task
        }
        var revision = plan.activities[0]
        revision.id = UUID()
        revision.taskType = .revision
        plan.activities.append(revision)
        let estimate = try XCTUnwrap(ExamReadiness.estimate(child: child, plans: [plan], currentWeek: plan,
                                                            historyDays: 40, today: today))
        XCTAssertEqual(estimate.topicsPerWeek, 5, accuracy: 0.001)
        XCTAssertEqual(estimate.topicsLeft, topics.count - 20)
        XCTAssertEqual(estimate.topicsThatFit, 50, "10 weeks before revision × 5 a week")
    }

    func testNextSession() {
        let date = PlanFixtures.date
        XCTAssertEqual(ExamReadiness.nextSession(after: date(2027, 4, 10)), "October–November 2027")
        XCTAssertEqual(ExamReadiness.nextSession(after: date(2027, 10, 20)), "April–May 2028")
        XCTAssertEqual(ExamReadiness.nextSession(after: date(2027, 2, 1)), "April–May 2027")
    }

    func testOpenBasicEducationPointsToTheAgency() throws {
        var child = PlanFixtures.levelC
        child.examDate = Calendar.current.date(byAdding: .day, value: 40, to: today)
        let week = WeeklyPlan.firstWeek(for: child, now: today)
        let estimate = try XCTUnwrap(ExamReadiness.estimate(child: child, plans: [week], currentWeek: week,
                                                            historyDays: 0, today: today))
        let insight = try XCTUnwrap(ExamReadiness.insight(for: child, estimate: estimate))
        expect(insight.message.contains("accredited agency"), insight.message)
    }
}

/// Question-paper links bundled with the syllabus: official NIOS links only, the right subject, and no papers for
/// levels without public exams.
final class QuestionPaperCatalogueTests: XCTestCase {
    private let catalogue = NIOSSyllabus.catalogue

    func testPapersAreOfficialLinksForPublicExamLevelsOnly() throws {
        for subject in catalogue.subjects {
            let papers = subject.papers ?? []
            if ["Grade 10", "Grade 12"].contains(subject.level) {
                XCTAssertEqual(papers.last?.kind, "archive", "\(subject.name) ends with the NIOS page of recent exams")
                XCTAssertLessThanOrEqual(papers.filter { $0.kind == "sample" }.count, 1)
            } else {
                XCTAssertTrue(papers.isEmpty, "\(subject.level) \(subject.name): no public exam, no papers")
            }
            for paper in papers {
                let host = try XCTUnwrap(URL(string: paper.url)?.host, paper.url)
                XCTAssertTrue(host == "nios.ac.in" || host.hasSuffix(".nios.ac.in"), paper.url)
                XCTAssertTrue(["sample", "past", "archive"].contains(paper.kind))
                if paper.kind != "archive", let code = subject.code {
                    // Every subject paper sits under its own code (file name or the sample-paper folder).
                    let file = URL(string: paper.url)!.lastPathComponent.removingPercentEncoding ?? ""
                    XCTAssertTrue(file.hasPrefix(code) || paper.url.contains("qpsra1"), "\(subject.name) \(code): \(paper.url)")
                }
            }
        }
        let grade12Maths = try XCTUnwrap(catalogue.subjects.first { $0.level == "Grade 12" && $0.code == "311" })
        XCTAssertEqual(grade12Maths.papers?.first?.title, "Sample paper with marking scheme")
    }

    func testEveryChapterLinkIsAnOfficialNIOSLink() throws {
        for subject in catalogue.subjects {
            for link in [subject.sourceURL] + subject.chapters.flatMap({ [$0.sourceURL] + $0.topics.map(\.sourceURL) }) {
                let host = try XCTUnwrap(URL(string: link)?.host, link)
                XCTAssertTrue(host == "nios.ac.in" || host.hasSuffix(".nios.ac.in"), link)
            }
        }
    }

    @MainActor func testOldCataloguesWithoutPapersStillLoad() throws {
        let json = #"{"id":"x","level":"Grade 10","name":"Hindi","code":"201","sourceURL":"https://nios.ac.in","sourceTitle":"t","edition":"e","coverage":"lessons","note":null,"chapters":[]}"#
        let subject = try JSONDecoder().decode(SyllabusSubject.self, from: Data(json.utf8))
        XCTAssertNil(subject.papers)
    }
}
