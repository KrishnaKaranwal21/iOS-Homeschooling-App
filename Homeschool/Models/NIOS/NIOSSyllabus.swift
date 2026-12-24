import Foundation

/// The offline catalogue is curated from official NIOS curriculum and study-material sources.
enum NIOSSyllabus {
    static let catalogue: SyllabusCatalogue = {
        guard let url = Bundle.main.url(forResource: "NIOSSyllabus", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let catalogue = try? JSONDecoder().decode(SyllabusCatalogue.self, from: data) else {
            return SyllabusCatalogue(subjects: [])
        }
        return catalogue
    }()

    /// One of `Curriculum.levels` for any way of writing a level or class, or nil when it is not a NIOS level.
    static func canonicalLevel(_ level: String) -> String? {
        switch level.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "level a", "a", "class 1", "class 2", "class 3", "grade 1", "grade 2", "grade 3": return "Level A"
        case "level b", "b", "class 4", "class 5", "grade 4", "grade 5": return "Level B"
        case "level c", "c", "class 6", "class 7", "class 8", "grade 6", "grade 7", "grade 8": return "Level C"
        case "grade 10", "secondary", "class 9", "class 10", "grade 9": return "Grade 10"
        case "grade 12", "senior secondary", "class 11", "class 12", "grade 11": return "Grade 12"
        default: return nil
        }
    }

    /// One key for the different names a subject goes by, so "EVS" and "Environmental Studies" match.
    static func subjectKey(_ name: String) -> String {
        let key = LearningProgress.subjectKey(name)
        switch key {
        case "basic mathematics": return "mathematics"
        case "science and technology": return "science & technology"
        case "environmental studies", "evs": return "environmental studies (evs)"
        case "basic computer skills": return "computer skills"
        case "physical education and yog", "physical education & yoga": return "physical education"
        default: return key
        }
    }

    static func subject(named name: String, level: String) -> SyllabusSubject? {
        guard let level = canonicalLevel(level) else { return nil }
        let key = subjectKey(name)
        return catalogue.subjects.first { $0.level == level && subjectKey($0.name) == key }
    }

    /// The topics to plan for a subject, in syllabus order. Empty when NIOS has no verified outline for it.
    static func planningTopics(for subjectName: String, level: String) -> [SyllabusTopic] {
        subject(named: subjectName, level: level)?.planningTopics ?? []
    }

    /// The syllabus of every subject the family chose for this child, in the order setup lists them.
    static func selectedSubjects(for child: Child) -> [SyllabusSubject] {
        guard child.curriculum.caseInsensitiveCompare("NIOS") == .orderedSame,
              let level = canonicalLevel(child.level) else { return [] }
        let curriculum = Curriculum.data(for: level)
        var subjects: [SyllabusSubject] = []
        // A subject offered in two groups is listed once.
        var seen: Set<String> = []
        for group in curriculum.groups {
            for option in group.options where curriculum.isSelected(group, option, in: child.selectedSubjects) {
                if seen.insert(subjectKey(option.name)).inserted {
                    subjects.append(syllabus(for: option, level: level))
                }
            }
        }
        return subjects
    }

    /// The catalogue's syllabus for a subject chosen in setup. Without a verified NIOS outline it has no chapters,
    /// only a link to the official course page.
    private static func syllabus(for option: SubjectOption, level: String) -> SyllabusSubject {
        if var subject = subject(named: option.name, level: level) {
            // Preserve the name selected in setup, even if NIOS uses a longer official title.
            subject.name = option.name
            return subject
        }
        return SyllabusSubject(id: "\(level)|\(subjectKey(option.name))", level: level, name: option.name, code: option.code,
                               sourceURL: officialIndex(for: level), coverage: "sourceOnly", chapters: [])
    }

    static func officialIndex(for level: String) -> String {
        switch canonicalLevel(level) {
        case "Grade 10": return "https://nios.ac.in/online-course-material/secondary-courses.aspx"
        case "Grade 12": return "https://nios.ac.in/online-course-material/sr-secondary-courses.aspx"
        default: return "https://nios.ac.in/departmentsunits/academic/open-basic-education-(obe)/obesimen.aspx"
        }
    }
}
