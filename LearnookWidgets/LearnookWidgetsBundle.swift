import SwiftUI
import WidgetKit

/// Learnook's widgets.
@main
struct LearnookWidgetsBundle: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        GatheringsWidget()
        ChatsWidget()
    }
}
