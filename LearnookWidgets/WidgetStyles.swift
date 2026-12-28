import SwiftUI

extension View {
    /// Fills the whole widget and puts the content in its top left corner.
    func fillsWidget() -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
