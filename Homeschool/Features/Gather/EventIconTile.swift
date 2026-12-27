import SwiftUI

/// A small square with only the icon of the event's category, such as a leaf for Nature.
struct EventIconTile: View {
    let event: Event

    var body: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            ZStack {
                event.artPalette.background
                Circle()
                    .fill(event.artPalette.accent)
                    .frame(width: side * 0.62, height: side * 0.62)
                Image(systemName: event.symbol)
                    .font(.system(size: side * 0.28))
                    .foregroundStyle(Event.artInk)
            }
        }
        .accessibilityHidden(true)
    }
}
