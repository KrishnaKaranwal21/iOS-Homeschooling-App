import SwiftUI

/// The same three setup pages, for a brand-new child.
struct AddChildFlow: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @State private var draft = Child.empty

    var body: some View {
        ChildSetupSteps(child: $draft, mode: .addChild, onCancel: { dismiss() }) {
            state.addChild(draft)
            dismiss()
        }
    }
}

/// The same three setup pages, opened on the page that holds the detail being edited.
struct EditChildFlow: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Child
    let startStep: Int
    let singleStep: Bool

    init(child: Child, startStep: Int, singleStep: Bool = false) {
        _draft = State(initialValue: child)
        self.startStep = startStep
        self.singleStep = singleStep
    }

    var body: some View {
        ChildSetupSteps(child: $draft, mode: .editChild, startStep: startStep, singleStep: singleStep,
                        onCancel: { dismiss() }) {
            state.updateChild(draft)
            dismiss()
        }
    }
}
