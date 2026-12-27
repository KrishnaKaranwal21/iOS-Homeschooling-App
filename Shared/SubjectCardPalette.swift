import SwiftUI

/// The paper and text colours of subject cards on Home, on Progress and in the widgets.
struct SubjectCardPalette {
    let paper: Color
    let ink: Color

    static let all = [
        SubjectCardPalette(paper: Color(hex: 0xEEE7FF), ink: Color(hex: 0x5940A5)),
        SubjectCardPalette(paper: Color(hex: 0xFFE7DD), ink: Color(hex: 0x9B4D3B)),
        SubjectCardPalette(paper: Color(hex: 0xE2F0E7), ink: Color(hex: 0x386553)),
        SubjectCardPalette(paper: Color(hex: 0xFFF1CE), ink: Color(hex: 0x88621E))
    ]

    /// The palette for the subject at `index` in a list. The colours start again after the last one.
    static func at(_ index: Int) -> SubjectCardPalette { all[index % all.count] }
}
