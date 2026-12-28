import Foundation
import XCTest
@testable import Homeschool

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
