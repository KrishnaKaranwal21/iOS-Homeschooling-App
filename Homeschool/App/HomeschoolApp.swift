import SwiftUI

/// App entry point: owns the single `AppState` and applies the app-wide look.
@main
struct HomeschoolApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var state = AppState()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView().environment(state).tint(Theme.ink)
                .toggleStyle(HomeschoolSwitchStyle())
                // Deliberately light-only for now; see the note on `Theme`.
                .preferredColorScheme(.light)
        }
        .onChange(of: scenePhase) { _, phase in
            // Ticks made in a widget while the app was away.
            if phase == .active {
                state.applyWidgetTicks()
                state.syncWidgets()
                Task {
                    await state.syncCommunity()
                    await state.backUpIfDue()
                }
            }
        }
    }
}
