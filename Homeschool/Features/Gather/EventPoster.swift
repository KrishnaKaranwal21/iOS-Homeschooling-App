import SwiftUI

/// A drawn cover for an event without a photo: a headline and soft shapes in the colours of its category.
/// Everything follows from the size it gets, so it looks the same on a small card and on a wide page.
struct EventPoster: View {
    let event: Event

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height
            let accent = event.artPalette.accent

            ZStack(alignment: .topLeading) {
                event.artPalette.background
                texts(width: width)
                RoundedRectangle(cornerRadius: width * 0.03)
                    .fill(accent.opacity(0.7))
                    .frame(width: width * 0.25, height: height * 0.28)
                    .position(x: width * 0.88, y: height * 0.86)
                Circle()
                    .fill(accent)
                    .frame(width: width * 0.29, height: width * 0.29)
                    .overlay {
                        Image(systemName: event.symbol)
                            .font(.system(size: width * 0.105))
                            .foregroundStyle(Event.artInk)
                    }
                    .position(x: width * 0.86, y: height * 0.48)
                Circle()
                    .fill(accent.opacity(0.8))
                    .frame(width: width / 15, height: width / 15)
                    .position(x: width * 0.62, y: height * 0.84)
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }

    private func texts(width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // An empty line at the top keeps the headline in the middle.
            Text(" ")
                .font(.system(size: max(8, width * 0.028), weight: .semibold))
            Spacer(minLength: 8)
            Text(headline)
                .font(.system(size: max(16, width * 0.06), weight: .heavy))
                .tracking(-0.5)
                .foregroundStyle(Event.artInk)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: width * 0.62, alignment: .leading)
            Spacer(minLength: 8)
            Text("Come curious. Leave inspired.")
                .font(.system(size: max(7, width * 0.026), weight: .medium))
                .foregroundStyle(Event.artInk.opacity(0.65))
        }
        .padding(width * 0.055)
        .frame(maxHeight: .infinity)
    }

    private var headline: String {
        switch event.normalizedCategory {
        case "Nature": "A little wonder.\nA world outside."
        case "Art": "Make a mess.\nMake something\nmarvellous."
        case "Music": "Find the rhythm.\nPlay together."
        case "Sports": "Run, jump,\nplay and grow."
        default: "Little questions.\nBig discoveries."
        }
    }
}

// MARK: - Colours

extension Event {
    /// Soft colours for each category, shared by the poster and the small icon tile.
    var artPalette: (background: Color, accent: Color) {
        switch normalizedCategory {
        case "Nature": (Color(hex: 0xDDF3E8), Color(hex: 0x9ADBBB))
        case "Art":    (Color(hex: 0xFCE4DB), Color(hex: 0xF5B09B))
        case "Music":  (Color(hex: 0xFDE3EE), Color(hex: 0xF4A9C8))
        case "Sports": (Color(hex: 0xE1EAFF), Color(hex: 0xA9C3FF))
        default:       (Color(hex: 0xEBE5FF), Color(hex: 0xC9B6FF))
        }
    }

    /// A soft purple-grey that is easy to read on every colour above.
    static let artInk = Color(hex: 0x4B4570)
}
