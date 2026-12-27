import SwiftUI

/// The selected child's subjects with how much of each is done. Opened from Progress.
struct SyllabusDashboardView: View {
    @Environment(AppState.self) private var state
    @State private var showAddChild = false

    private var child: Child { state.child }

    var body: some View {
        let subjects = NIOSSyllabus.selectedSubjects(for: child)
        let progress = SyllabusProgress(plans: state.learningPlans(for: child.id))
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header
                if subjects.isEmpty {
                    ContentUnavailableView("Choose a NIOS level", systemImage: "books.vertical",
                        description: Text("Your child’s level and chosen subjects determine the syllabus. Choose them in your child’s learning profile."))
                }
                ForEach(Array(subjects.enumerated()), id: \.element.id) { index, subject in
                    NavigationLink {
                        SyllabusSubjectView(subject: subject, childID: child.id, paletteIndex: index)
                    } label: {
                        card(for: subject, palette: .at(index), progress: progress)
                    }
                    .buttonStyle(.plain)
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
        .onAppear { state.prepareHomeWeek(for: child.id) }
        .onChange(of: child.id) { _, id in state.prepareHomeWeek(for: id) }
    }

    private var header: some View {
        HStack {
            Text("Syllabus").pageTitle()
            Spacer()
            ChildSwitcherMenu(onAddChild: { showAddChild = true }) {
                HStack(spacing: 7) {
                    AvatarView(initials: String(child.displayName.prefix(1)), size: 28)
                    Text(child.displayName).font(.subheadline.weight(.medium)).lineLimit(1)
                    Image(systemName: "chevron.down").accessibilityHidden(true).font(.caption)
                }
                .padding(9).gatherGlass(in: Capsule(), tint: Theme.lavender.opacity(0.25))
            }
        }
    }

    private func card(for subject: SyllabusSubject, palette: SubjectCardPalette, progress: SyllabusProgress) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: SubjectCardPalette.symbol(for: subject.name))
                    .font(.title2).foregroundStyle(palette.ink).frame(width: 46, height: 46)
                    .background(.white.opacity(0.8), in: .rect(cornerRadius: 14))
                VStack(alignment: .leading, spacing: 4) {
                    Text(subject.name).font(.title3.bold()).multilineTextAlignment(.leading)
                    Text(outlineText(for: subject)).font(.caption).foregroundStyle(Theme.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").accessibilityHidden(true)
                    .font(.subheadline.weight(.semibold)).foregroundStyle(palette.ink)
            }
            if subject.hasOutline {
                let doneCount = progress.count(.completed, in: subject)
                ProgressView(value: Double(doneCount), total: Double(subject.topics.count)).tint(palette.ink)
                HStack {
                    Label("\(doneCount) completed", systemImage: "checkmark.circle")
                    Spacer()
                    Text("\(progress.count(.planned, in: subject)) this week")
                }
                .font(.caption.weight(.medium)).foregroundStyle(palette.ink)
            } else {
                Text("View the NIOS source and outline availability.").font(.footnote).foregroundStyle(palette.ink)
            }
        }
        .padding(20)
        .borderedCard(palette.paper, cornerRadius: 26, border: .white, lineWidth: 1.5)
        .accessibilityElement(children: .combine)
    }

    /// "12 chapters · 48 topics"
    private func outlineText(for subject: SyllabusSubject) -> String {
        guard subject.hasOutline else { return "Official materials" }
        let parts = subject.chapters.allSatisfy(\.isArea) ? "learning areas" : "chapters"
        return "\(subject.chapters.count) \(parts) · \(subject.topics.count) topics"
    }
}

#Preview("Syllabus") {
    SyllabusDashboardView()
        .environment(AppState())
}
