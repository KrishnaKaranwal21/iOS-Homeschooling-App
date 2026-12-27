import SwiftUI

// MARK: - IconTile

/// A small coloured square with an icon, in front of a title.
struct IconTile: View {
    let symbol: String
    var size: CGFloat = 32
    var fontSize: CGFloat = 14
    var cornerRadius: CGFloat = 10
    var color = Theme.gatherAccent
    var background = Theme.lilac

    var body: some View {
        Image(systemName: symbol)
            .scaledFont(fontSize, weight: .semibold)
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(background, in: .rect(cornerRadius: cornerRadius))
            .accessibilityHidden(true)
    }
}

// MARK: - RoundIcon

/// A symbol in a lavender circle, such as the one in front of "New group". Its size is set with `scaledFont`.
struct RoundIcon: View {
    let symbol: String
    var size: CGFloat = 48

    var body: some View {
        Image(systemName: symbol)
            .foregroundStyle(Theme.ink)
            .frame(width: size, height: size)
            .background(Circle().fill(Theme.lavender))
    }
}

// MARK: - ProfileInitial

/// The first letter of a person's name in a coloured circle. Unlike `AvatarView`, the letter grows with the text size.
struct ProfileInitial: View {
    let letter: String
    let size: CGFloat
    let fontSize: CGFloat
    var color = Theme.lavender

    var body: some View {
        Text(letter)
            .scaledFont(fontSize, weight: .bold)
            .foregroundStyle(Theme.ink)
            .frame(width: size, height: size)
            .background(Circle().fill(color))
    }
}
