import SwiftUI
import MapKit
import PhotosUI
import EventKitUI

// MARK: - EventAttendButtonStyle

struct EventAttendButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaledFont(17, weight: .semibold, maxScale: 1.25)
            .foregroundStyle(Color(hex: 0xFFFFFF))
            .frame(minWidth: 100, minHeight: 46).padding(.horizontal, 16)
            .background(LinearGradient(colors: [Color(hex: 0x2A2A2D), Color(hex: 0x1B1D1C)], startPoint: .top, endPoint: .bottom), in: Capsule())
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}
