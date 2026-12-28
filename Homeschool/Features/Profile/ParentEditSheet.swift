import SwiftUI

/// Sheet for editing the signed-in parent's name and mobile number.
struct ParentEditSheet: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss

    private let email: String
    @State private var name: String
    @State private var mobile: String
    @State private var saveFailed = false

    init(account: Account?) {
        email = account?.email ?? ""
        _name = State(initialValue: account?.name ?? "")
        _mobile = State(initialValue: account?.mobile ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Your details") {
                    TextField("Full name", text: $name)
                        .textContentType(.name)
                    PhoneField(number: $mobile)
                    LabeledContent("Email", value: email)
                }
                Section {
                } footer: {
                    Text("Your email is how you sign in, so it can’t be changed here.")
                }
            }
            .navigationTitle("Your details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save) }
            }
            .alert("Couldn’t save your details", isPresented: $saveFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Your signed-in account couldn’t be restored. Your entries are still here. Please sign in again to save them.")
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() {
        if state.updateAccount(name: name, mobile: mobile) { dismiss() } else { saveFailed = true }
    }
}
