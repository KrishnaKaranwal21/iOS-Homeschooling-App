import SwiftUI

/// The Syllabus tab: the selected child's subjects with how much of each is covered.
struct SyllabusDashboardView: View {
    @Environment(AppState.self) private var state
    @State private var showAddChild = false
    @State private var editingPaper: SyllabusSubject?
    @State private var draftDate = Date()
    private var subjects: [SyllabusSubject] { NIOSSyllabus.selectedSubjects(for: state.child) }
    private var progress: SyllabusProgress { SyllabusProgress(plans: state.learningPlans(for: state.child.id)) }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack {
                    Text("Syllabus").pageTitle()
                    Spacer()
                    ChildSwitcherMenu(onAddChild: { showAddChild = true }) {
                        HStack(spacing: 7) {
                            AvatarView(initials: String(state.child.displayName.prefix(1)), size: 28)
                            Text(state.child.displayName).font(.subheadline.weight(.medium)).lineLimit(1)
                            Image(systemName: "chevron.down").accessibilityHidden(true).font(.caption)
                        }
                        .padding(9).gatherGlass(in: Capsule(), tint: Theme.lavender.opacity(0.25))
                    }
                }
                if subjects.isEmpty {
                    ContentUnavailableView("Choose a NIOS level", systemImage: "books.vertical",
                        description: Text("Your child’s level and chosen subjects determine the syllabus. Choose them in your child’s learning profile."))
                } else {
                    examSchedule
                    ForEach(Array(subjects.enumerated()), id: \.element.id) { index, subject in
                        NavigationLink {
                            SyllabusSubjectView(subject: subject, childID: state.child.id, paletteIndex: index)
                        } label: {
                            subjectCard(subject, index: index)
                        }.buttonStyle(.plain)
                    }
                }
                Text("Sources checked 17 Nov 2026 · Available offline")
                    .font(.caption2).foregroundStyle(Theme.secondary)
            }
            .padding(20).frame(maxWidth: 680).frame(maxWidth: .infinity)
        }
        .background(Theme.background)
        .navigationTitle("").navigationBarTitleDisplayMode(.inline)
        .scrollNavigationTitle("Syllabus")
        .toolbarVisibility(.visible, for: .navigationBar)
        .fullScreenCover(isPresented: $showAddChild) { AddChildFlow() }
        .onAppear { state.prepareHomeWeek(for: state.child.id) }
        .onChange(of: state.child.id) { _, id in state.prepareHomeWeek(for: id) }
    }

    private var examSchedule: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 14) {
                Text("Enter dates from the NIOS date sheet or your accredited agency. The planner schedules unfinished topics before each paper.")
                    .font(.subheadline)
                if subjects.contains(where: { state.child.examDates?[$0.id] == nil && state.child.examCutoff(for: $0, asOf: .now) != nil }) {
                    Text("Without a paper date, the provisional goal is to finish by 31 March 2027. NIOS expects exams in early April.")
                        .font(.footnote).foregroundStyle(Theme.secondary)
                    Link("NIOS April 2027 notice", destination: URL(string: "https://cdn.nios.ac.in/cms/documents/2026/Nov/27/1795757667_ExamCentre_Acceptance_April_2027.pdf")!)
                }
                Link("Check NIOS exam notices", destination: ExamCalendar.noticeURL)
                ForEach(subjects) { subject in
                    Divider()
                    VStack(alignment: .leading, spacing: 6) {
                        Text(subject.name).font(.headline)
                        if let date = state.child.examDates?[subject.id] {
                            DatePicker("Exam date", selection: Binding(get: {
                                state.child.examDates?[subject.id] ?? date
                            }, set: { setExam($0, for: subject) }), displayedComponents: .date)
                            Button("Clear exam date") { setExam(nil, for: subject) }
                                .font(.footnote)
                        } else {
                            Button("Set exam date") { draftDate = .now; editingPaper = subject }
                        }
                        if subject.planningTopics.isEmpty {
                            Text("No verified topic list is available for this subject.").font(.footnote)
                        } else if let cutoff = state.child.examCutoff(for: subject, asOf: .now) {
                            let days = state.child.studyDays(from: Calendar.current.startOfDay(for: .now), before: cutoff)
                            Text(days == 0 ? "No study days left before this paper." : "\(days) study days remaining")
                                .font(.footnote).foregroundStyle(Theme.secondary)
                        }
                    }
                }
            }.padding(.top, 10)
        } label: {
            Label("NIOS exam dates", systemImage: "calendar").font(.headline)
        }
        .padding().background(Theme.surface, in: .rect(cornerRadius: 18))
        .sheet(item: $editingPaper) { subject in
            NavigationStack {
                Form {
                    Text(subject.name).font(.headline)
                    DatePicker("Exam date", selection: $draftDate, displayedComponents: .date)
                        .datePickerStyle(.graphical)
                }
                .navigationTitle("Set exam date").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { editingPaper = nil } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") { setExam(draftDate, for: subject); editingPaper = nil }
                    }
                }
            }
        }
    }

    private func setExam(_ date: Date?, for subject: SyllabusSubject) {
        var child = state.child
        var dates = child.examDates ?? [:]
        dates[subject.id] = date.map { Calendar.current.startOfDay(for: $0) }
        child.examDates = dates
        state.updateChild(child)
        state.prepareHomeWeek(for: child.id)
    }

    private func subjectCard(_ subject: SyllabusSubject, index: Int) -> some View {
        let palette = SubjectCardPalette.all[index % SubjectCardPalette.all.count]
        let done = progress.count(.completed, in: subject)
        let planned = progress.count(.planned, in: subject)
        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: SubjectCardPalette.symbol(for: subject.name))
                    .font(.title2).foregroundStyle(palette.ink).frame(width: 46, height: 46)
                    .background(.white.opacity(0.8), in: .rect(cornerRadius: 14))
                VStack(alignment: .leading, spacing: 4) {
                    Text(subject.name).font(.title3.bold()).multilineTextAlignment(.leading)
                    Text(subject.hasOutline ? "\(subject.chapters.count) \(subject.chapters.allSatisfy { $0.kind == "competency" } ? "learning areas" : "chapters") · \(subject.topics.count) topics" : "Official materials")
                        .font(.caption).foregroundStyle(Theme.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").accessibilityHidden(true).font(.subheadline.weight(.semibold)).foregroundStyle(palette.ink)
            }
            if subject.hasOutline {
                ProgressView(value: Double(done), total: Double(max(1, subject.topics.count))).tint(palette.ink)
                HStack {
                    Label("\(done) completed", systemImage: "checkmark.circle")
                    Spacer()
                    Text("\(planned) this week")
                }.font(.caption.weight(.medium)).foregroundStyle(palette.ink)
            } else {
                Text("View the NIOS source and outline availability.").font(.footnote).foregroundStyle(palette.ink)
            }
        }
        .padding(20).background(palette.paper, in: .rect(cornerRadius: 26))
        .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(.white, lineWidth: 1.5))
        .accessibilityElement(children: .combine)
    }
}

#Preview("Syllabus") {
    SyllabusDashboardView()
        .environment(AppState())
}
