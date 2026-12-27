import SwiftUI

// MARK: - Color extensions

extension Color {
    /// A colour from a hex number, such as `Color(hex: 0xD0C8FA)`.
    init(hex: UInt, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}

// MARK: - Theme

/// The colours of the app and its widgets, and the app's layout sizes.
///
/// Learnook is **light-appearance only by design**: its pastel cards and illustrations were drawn for a warm
/// off-white page. The light lock is set in `HomeschoolApp` (`preferredColorScheme`) and in the build settings
/// (`UIUserInterfaceStyle = Light`). Dark Mode would need a dark variant of every colour below and of the inline
/// colours in `Features/`, and then removing both locks.
enum Theme {
    // MARK: Page and text

    static let background  = Color(hex: 0xFAFAF8)
    static let surface     = Color(hex: 0xFFFFFF)
    static let ink         = Color(hex: 0x1B1D1C)
    static let obsidian    = Color(hex: 0x1A1A1A)
    static let muted       = Color(hex: 0x6B6B6B)
    static let secondary   = Color(hex: 0x6E6E78)
    static let systemGray  = Color(hex: 0x8E8E93)
    static let warmText    = Color(hex: 0x9C4A4B)
    /// Green text for completed tasks and topics.
    static let doneText    = Color(hex: 0x386553)

    // MARK: Brand colours

    static let lavender      = Color(hex: 0xD0C8FA)
    static let lavenderLight = Color(hex: 0xD9D2FF)
    static let lavenderPale  = Color(hex: 0xE6E1FF)
    static let accent        = Color(hex: 0x7457C8)
    static let accentFill    = Color(hex: 0x7561D2)
    /// Numbers and rings on Home and Progress, and the light surface behind them.
    static let deepPurple    = Color(hex: 0x4430A5)
    static let purpleSurface = Color(hex: 0xE6DEFF)
    static let coral         = Color(hex: 0xF0937E)
    static let pink          = Color(hex: 0xF7C9C9)
    static let pinkLight     = Color(hex: 0xFFF0F0)
    static let pinkBorder    = Color(hex: 0xEFB4B4)
    static let blush         = Color(hex: 0xFFC8C9)
    static let yellow        = Color(hex: 0xFFF7B0)

    // MARK: Buttons, fields and borders

    static let buttonFill  = Color(hex: 0x1B1D1C)
    static let buttonText  = Color.white
    /// Dark grey for "Download" and "Add to calendar".
    static let charcoal    = Color(hex: 0x333238)
    static let field       = Color(hex: 0xF0F0F3)
    static let pillFill    = Color(hex: 0xF2F2F7)
    static let loadingFill = Color(hex: 0xEEEEF0)
    static let paleGray    = Color(hex: 0xEEEEEE)
    static let dotInactive = Color(hex: 0xD9D9D6)
    static let cardBorder  = Color(hex: 0xEFECE6)
    static let checkBorder = Color(hex: 0xD1D5DB)

    // MARK: Gather: purple-tinted greys and fills

    static let gatherText   = Color(hex: 0x77748F)
    static let gatherAccent = Color(hex: 0x3D2FA0)
    static let lilac        = Color(hex: 0xEFEBFC)
    static let lilacBorder  = Color(hex: 0xDDD7F5)
    static let chipFill     = Color(hex: 0xF0EFF8)

    // MARK: Tab bar

    static let tabSelected        = Color(hex: 0x6F6A9A)
    static let tabIconInactive    = Color(hex: 0xB5AED0)
    /// Unselected tab icon and label: a little lighter than `tabSelected`.
    static let tabUnselectedIcon  = Color(hex: 0x9A94BA)
    static let tabUnselectedLabel = Color(hex: 0x8A85AA)

    // MARK: Sizes

    /// Corner radius of the white cards.
    static let insetRadius: CGFloat = 24

    enum Spacing {
        static let m: CGFloat = 16
        static let l: CGFloat = 24
    }
}
