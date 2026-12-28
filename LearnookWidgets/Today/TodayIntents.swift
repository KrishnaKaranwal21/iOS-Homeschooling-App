import AppIntents
import WidgetKit

/// A child the widget can show, from the app's last snapshot.
struct ChildEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Child"
    static let defaultQuery = ChildQuery()

    let id: String
    let name: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct ChildQuery: EntityQuery {
    private var all: [ChildEntity] {
        (WidgetStore.loadSnapshot()?.children ?? []).map { ChildEntity(id: $0.id.uuidString, name: $0.name) }
    }

    func entities(for identifiers: [String]) async throws -> [ChildEntity] {
        all.filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [ChildEntity] { all }
}

/// The widget's setting: which child it shows (the child open in the app when not chosen).
struct ChooseChildIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Choose a child"
    static let description = IntentDescription("Shows today's learning for one child.")

    @Parameter(title: "Child")
    var child: ChildEntity?

    /// Off hides the child's name, for a Home Screen or Lock Screen others can see.
    @Parameter(title: "Show name", default: true)
    var showName: Bool
}

/// Ticks or unticks a task from the widget. The app applies it the usual way the next time it opens.
struct ToggleTaskIntent: AppIntent {
    static let title: LocalizedStringResource = "Tick a task"
    static let isDiscoverable = false

    @Parameter(title: "Task") var taskID: String
    @Parameter(title: "Child") var childID: String

    init() {}

    init(taskID: UUID, childID: UUID) {
        self.taskID = taskID.uuidString
        self.childID = childID.uuidString
    }

    func perform() async throws -> some IntentResult {
        if let task = UUID(uuidString: taskID), let child = UUID(uuidString: childID) {
            WidgetStore.toggle(taskID: task, childID: child)
        }
        return .result()
    }
}
