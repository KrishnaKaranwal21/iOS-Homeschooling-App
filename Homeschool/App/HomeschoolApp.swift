import SwiftUI

/// App entry point: owns the single `AppState` and applies the app-wide look.
@main
struct HomeschoolApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var state = AppState()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(state)
                .tint(Theme.ink)
                .toggleStyle(HomeschoolSwitchStyle())
                // Light only on purpose; see the note on `Theme`.
                .preferredColorScheme(.light)
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            // Ticks made in a widget while the app was away.
            state.applyWidgetTicks()
            state.syncWidgets()
            Task {
                await state.syncCommunity()
                await state.backUpIfDue()
            }
        }
    }
}
