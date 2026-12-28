import SwiftUI

/// Links to a subject's official NIOS question papers: the sample paper, past papers and the page with recent exams.
/// Closed at first, so the chapters stay the main thing on the page.
struct SyllabusPapersCard: View {
    let papers: [ExamPaper]
    let ink: Color
    let motion: Animation
    @State private var isOpen = false

    private var hasArchive: Bool { papers.contains { $0.kind == "archive" } }

    /// "Sample paper · 3 past papers · recent exams"
    private var summary: String {
        var parts: [String] = []
        if papers.contains(where: { $0.kind == "sample" }) { parts.append("Sample paper") }
        let pastCount = papers.filter { $0.kind == "past" }.count
        if pastCount > 0 { parts.append("\(pastCount) past paper\(pastCount == 1 ? "" : "s")") }
        if hasArchive { parts.append("recent exams") }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(motion) { isOpen.toggle() }
            } label: {
                heading
            }
            .buttonStyle(CardPressStyle())
            .accessibilityValue(isOpen ? "Expanded" : "Collapsed")

            if isOpen {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(papers) { paper in
                        if let url = URL(string: paper.url) { link(to: paper, url: url) }
                    }
                    if hasArchive {
                        Text("Recent exams come as one file for all subjects. Open it on a computer.")
                            .scaledFont(11, maxScale: 1.2).foregroundStyle(Theme.secondary)
                            .padding(.horizontal, 4).padding(.top, 2)
                    }
                }
                .padding(.horizontal, 10).padding(.bottom, 10)
            }
        }
        .foregroundStyle(Theme.ink)
        .background(Theme.field)
        .clipShape(RoundedRectangle(cornerRadius: 24))
    }

    private var heading: some View {
        HStack(spacing: 12) {
            Image(systemName: "doc.text.magnifyingglass")
                .scaledFont(16, weight: .semibold).foregroundStyle(ink)
                .frame(width: 36, height: 36)
                .background(Theme.surface, in: .rect(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 2) {
                Text("Question papers").scaledFont(15, weight: .semibold, maxScale: 1.25)
                Text(summary).scaledFont(11, maxScale: 1.2).foregroundStyle(Theme.secondary)
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.down")
                .scaledFont(14, weight: .semibold).foregroundStyle(ink)
                .rotationEffect(.degrees(isOpen ? 180 : 0))
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .contentShape(Rectangle())
    }

    private func link(to paper: ExamPaper, url: URL) -> some View {
        Link(destination: url) {
            HStack(spacing: 10) {
                Image(systemName: paper.kind == "archive" ? "archivebox" : "doc.text")
                    .scaledFont(13, weight: .semibold).foregroundStyle(ink).frame(width: 22)
                Text(paper.title).scaledFont(14, weight: .medium, maxScale: 1.25)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                Image(systemName: "arrow.up.right").scaledFont(11, weight: .semibold)
                    .foregroundStyle(Theme.secondary)
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 12).padding(.vertical, 10)
            .background(Theme.surface, in: .rect(cornerRadius: 14))
        }
    }
}
