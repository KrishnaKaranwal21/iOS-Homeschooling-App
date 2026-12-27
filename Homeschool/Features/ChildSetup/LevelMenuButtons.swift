import SwiftUI

/// The NIOS levels as the buttons of a menu, each with its classes: "Level B · Classes 4–5".
struct LevelMenuButtons: View {
    let onSelect: (String) -> Void

    var body: some View {
        ForEach(Curriculum.levels, id: \.self) { level in
            Button("\(Curriculum.displayName(for: level)) · \(AgeRules.rule(for: level)?.grade ?? "")") { onSelect(level) }
        }
    }
}
