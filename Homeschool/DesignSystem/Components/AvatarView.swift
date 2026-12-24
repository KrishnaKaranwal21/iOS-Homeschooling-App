import SwiftUI

/// A circle showing a person's initials; the initials scale with `size`.
struct AvatarView: View {
    let initials: String
    var color: Color = Theme.lavender
    var size: CGFloat = 48

    var body: some View {
        Text(initials)
            .font(.system(size: size * 0.36, weight: .semibold))
            .frame(width: size, height: size)
            .background(color, in: Circle())
    }
}
