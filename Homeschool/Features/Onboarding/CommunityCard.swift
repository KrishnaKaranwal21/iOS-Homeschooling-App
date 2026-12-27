import SwiftUI

// MARK: - CommunityCard

/// The card on the second page of the introduction, about meeting other families.
struct CommunityCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("A little less solo.")
                .scaledFont(28, weight: .bold, maxScale: 1.15)
                .tracking(-0.8)
                .foregroundStyle(Theme.ink)
                .padding(.top, 4)

            HStack {
                SmileyFace()
                Spacer()
                circle("bubble.left.and.bubble.right", fontSize: 24, color: Theme.blush)
                Spacer()
                circle("heart", fontSize: 22, color: Theme.coral)
            }
            .padding(.horizontal, 16)
            .padding(.top, 26)

            HStack(spacing: 10) {
                Image(systemName: "leaf").scaledFont(15, maxScale: 1.15)
                Text("Nature-walk people").scaledFont(16, maxScale: 1.15)
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(Theme.surface, in: Capsule())
            .padding(.leading, 28)
            .padding(.top, 24)

            Text("“Same here” parents")
                .scaledFont(16, maxScale: 1.15)
                .foregroundStyle(.white)
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
                .background(Theme.buttonFill, in: Capsule())
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.top, 14)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, 22)
    }

    private func circle(_ symbol: String, fontSize: CGFloat, color: Color) -> some View {
        Image(systemName: symbol)
            .scaledFont(fontSize, maxScale: 1.15)
            .foregroundStyle(Theme.ink)
            .frame(width: 54, height: 54)
            .background(color, in: .circle)
    }
}

// MARK: - SmileyFace

/// Two white eyes and a smile on a black circle.
private struct SmileyFace: View {
    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                eye
                eye
            }
            Smile()
                .stroke(.white, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .frame(width: 24, height: 8)
        }
        .offset(y: -1)
        .frame(width: 54, height: 54)
        .background(Theme.buttonFill, in: .circle)
    }

    private var eye: some View {
        Circle().fill(.white).frame(width: 11, height: 11)
    }
}

private struct Smile: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY),
                          control: CGPoint(x: rect.midX, y: rect.maxY * 1.6))
        return path
    }
}
