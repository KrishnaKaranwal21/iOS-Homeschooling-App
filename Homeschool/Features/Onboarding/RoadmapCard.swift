import SwiftUI

/// The card on the first page of the introduction: a child's interest and grade, with lines that lead to an arrow.
struct RoadmapCard: View {
    private let diagramWidth: CGFloat = 285
    private let diagramHeight: CGFloat = 142

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("One interest.\nSo many directions.")
                .scaledFont(28, weight: .bold, maxScale: 1.15)
                .tracking(-0.8)
                .foregroundStyle(Theme.ink)
                .padding(.top, 4)

            Spacer(minLength: 16)

            // Shrinks a little on narrow phones, so that it always fits in the card.
            Color.clear
                .frame(height: diagramHeight)
                .overlay(alignment: .topLeading) { diagram }
                .visualEffect { content, card in
                    content.scaleEffect(min(1, card.size.width / diagramWidth), anchor: .topLeading)
                }
        }
        .padding(.horizontal, 22)
        .padding(.top, 24)
        .padding(.bottom, 22)
    }

    private var diagram: some View {
        ZStack(alignment: .topLeading) {
            lines.stroke(Theme.ink.opacity(0.7), lineWidth: 1.5)
            interestBox
                .frame(width: 192, height: 64)
            gradeBox
                .frame(width: 114, height: 64)
                .offset(y: 78)
            Image(systemName: "arrow.right")
                .scaledFont(13, weight: .semibold, maxScale: 1.15)
                .foregroundStyle(Theme.ink)
                .frame(width: 32, height: 32)
                .background(Theme.blush, in: .circle)
                .offset(x: 253, y: 55)
        }
        .frame(width: diagramWidth, height: diagramHeight, alignment: .topLeading)
    }

    /// Both boxes meet in a line on the right, and from its middle a short line goes to the arrow.
    private var lines: Path {
        Path { path in
            path.move(to: CGPoint(x: 192, y: 32))
            path.addLine(to: CGPoint(x: 232, y: 32))
            path.addLine(to: CGPoint(x: 232, y: 110))
            path.addLine(to: CGPoint(x: 114, y: 110))
            path.move(to: CGPoint(x: 232, y: 71))
            path.addLine(to: CGPoint(x: 254, y: 71))
        }
    }

    private var interestBox: some View {
        HStack(spacing: 10) {
            Image(systemName: "chevron.left.forwardslash.chevron.right")
                .scaledFont(17, maxScale: 1.15)
            VStack(alignment: .leading, spacing: 2) {
                Text("Their current obsession")
                    .scaledFont(10, maxScale: 1.15)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text("CODING")
                    .scaledFont(22, weight: .medium, maxScale: 1.15)
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(Theme.buttonFill, in: .rect(cornerRadius: 12))
    }

    private var gradeBox: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("STARTING POINT")
                .scaledFont(9, maxScale: 1.15)
                .foregroundStyle(Theme.muted)
            Text("Grade 10")
                .scaledFont(22, maxScale: 1.15)
                .foregroundStyle(Theme.ink)
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(Theme.surface, in: .rect(cornerRadius: 12))
    }
}
