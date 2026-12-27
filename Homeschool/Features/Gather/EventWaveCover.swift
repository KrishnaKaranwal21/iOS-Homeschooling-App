import SwiftUI

/// The wide cover at the top of an event page, with round corners and a gentle wave along the bottom.
struct EventWaveCover: View {
    let event: Event
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        EventCover(event: event)
            .frame(height: sizeClass == .regular ? 300 : 200)
            .clipShape(WaveShape())
    }
}

private struct WaveShape: Shape {
    func path(in rect: CGRect) -> Path {
        let radius: CGFloat = 40
        // The left end of the wave is higher than the right end.
        let leftBottom = rect.maxY - 34

        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + radius))
        path.addQuadCurve(to: CGPoint(x: rect.minX + radius, y: rect.minY),
                          control: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - radius, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + radius),
                          control: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - radius))
        path.addQuadCurve(to: CGPoint(x: rect.maxX - radius, y: rect.maxY),
                          control: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addCurve(to: CGPoint(x: rect.minX + radius, y: leftBottom),
                      control1: CGPoint(x: rect.maxX * 0.62, y: rect.maxY + 8),
                      control2: CGPoint(x: rect.maxX * 0.38, y: leftBottom - 30))
        path.addQuadCurve(to: CGPoint(x: rect.minX, y: leftBottom - radius),
                          control: CGPoint(x: rect.minX, y: leftBottom))
        path.closeSubpath()
        return path
    }
}
