import SwiftUI

/// Setting up the first child, right after signing up.
struct ChildSetupFlowView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        @Bindable var state = state
        ChildSetupSteps(child: $state.child, mode: .onboarding) { state.advance(to: .main) }
    }
}

/// Adding another child.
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

/// Changing one page of a child's setup, opened from Profile.
struct EditChildFlow: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Child
    private let page: ChildSetupPage

    init(child: Child, page: ChildSetupPage) {
        _draft = State(initialValue: child)
        self.page = page
    }

    var body: some View {
        ChildSetupSteps(child: $draft, mode: .edit, startPage: page, onCancel: { dismiss() }) {
            state.updateChild(draft)
            dismiss()
        }
    }
}
