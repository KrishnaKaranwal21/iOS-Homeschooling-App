import SwiftUI

/// Hides the tab bar while a page is open. `AppState` counts these pages, because the next one appears before the
/// last one is gone.
private struct HidesTabBar: ViewModifier {
    @Environment(AppState.self) private var state

    func body(content: Content) -> some View {
        content
            .toolbarVisibility(.hidden, for: .tabBar)
            .onAppear { state.tabBarHideCount += 1 }
            .onDisappear { state.tabBarHideCount = max(0, state.tabBarHideCount - 1) }
    }
}

extension View {
    func hidesTabBar() -> some View { modifier(HidesTabBar()) }
}
