import SwiftUI

/// Settings → Privacy → Learning pilot: what joining means, the family's consent, and the file they send.
struct PilotView: View {
    @Environment(AppState.self) private var state
    @State private var agreed = false
    @State private var confirmLeave = false
    @State private var exportURL: URL?
    @State private var exportFailed = false

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                if let enrollment = state.pilot.enrollment {
                    joined(enrollment)
                } else {
                    about
                    consent
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8).padding(.bottom, 32)
        }
        .background(Theme.background)
        .navigationTitle("Learning pilot")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Leave the pilot?", isPresented: $confirmLeave, titleVisibility: .visible) {
            Button("Leave the pilot", role: .destructive) {
                state.leavePilot()
                // Joining again asks for consent again.
                agreed = false
                exportURL = nil
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Every child goes back to your Smart planning setting. Files you already sent stay with the Learnook team; ask them if you’d like those deleted.")
        }
    }

    // MARK: - Before joining

    private var about: some View {
        ProfileCard(symbol: "flask", title: "Help test Smart planning",
                    subtitle: "A small group of families helps us check whether Smart planning really helps children learn.") {
            VStack(alignment: .leading, spacing: 14) {
                point("doc.text", "What you share",
                      "Each child’s learning log: which tasks were planned, ticked, moved or removed, your “How did it go?” answers, dates and subjects. Also their level, hours, help hours, learning days and days to the exam.")
                point("eye.slash", "Never shared",
                      "Names, dates of birth, interests, photos, chats, your account, or anything you type yourself, like task names, steps and notes. Each child gets a random pilot number instead of their name.")
                point("square.and.arrow.up", "You send it yourself",
                      "Nothing is sent automatically. When the team asks, you make a file here and send it the way they asked, for example by email. You can look at it first.")
                point("arrow.left.arrow.right", "A fair comparison",
                      "To see whether Smart planning helps, each child gets either the smart plan or the usual plan during the pilot. With more than one child, they may get different plans. You’ll see which one each child has.")
                point("hand.raised", "Leave any time",
                      "Leaving puts every child back on your usual setting at once.")
            }
        }
    }

    private var consent: some View {
        VStack(spacing: 14) {
            Toggle(isOn: $agreed) {
                Text("I’m the parent or guardian, I’ve read this, and I agree to my children taking part.")
                    .scaledFont(15, maxScale: 1.3)
                    .foregroundStyle(Theme.ink)
            }
            .tint(Theme.tabSelected)
            .padding(16)
            .background(Theme.surface, in: .rect(cornerRadius: 20))
            Button("Join the pilot") { state.joinPilot() }
                .buttonStyle(.primaryHomeschool(isDimmed: !agreed))
                .disabled(!agreed)
                .accessibilityHint(agreed ? "" : "Agree first, using the switch above")
        }
    }

    // MARK: - After joining

    private func joined(_ enrollment: PilotEnrollment) -> some View {
        VStack(spacing: 18) {
            ProfileCard(symbol: "checkmark.seal", title: "You’re in the pilot",
                        subtitle: "Joined \(enrollment.joinedOn.formatted(date: .long, time: .omitted)). Thank you!") {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(state.children) { child in
                        if let member = enrollment.member(for: child.id) {
                            HStack {
                                Text(child.displayName).scaledFont(16, weight: .medium, maxScale: 1.25)
                                Spacer(minLength: 8)
                                Text(member.arm == .adaptive ? "Smart plan" : "Usual plan")
                                    .scaledFont(14, weight: .semibold, maxScale: 1.25)
                                    .foregroundStyle(Theme.gatherAccent)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    if !state.preferences.smartPlanning {
                        Label("Smart planning is off, so every child has the usual plan. Turn it on in Privacy for the comparison to work.",
                              systemImage: "exclamationmark.triangle")
                            .scaledFont(13, maxScale: 1.3)
                            .foregroundStyle(Theme.gatherText)
                    }
                }
            }
            ProfileCard(symbol: "square.and.arrow.up", title: "Send your file",
                        subtitle: "Make a file of your children’s learning logs, without names, and send it to the Learnook team the way they asked.") {
                if let exportURL {
                    ShareLink(item: exportURL) {
                        Label("Share the pilot file", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(.primaryHomeschool)
                } else if exportFailed {
                    Text("The file couldn’t be made. Please try again later.")
                        .scaledFont(14, maxScale: 1.3).foregroundStyle(Theme.gatherText)
                }
            }
            .task(id: enrollment) {
                do { exportURL = try state.writePilotExport() } catch { exportFailed = true }
            }
            Button { confirmLeave = true } label: {
                Text("Leave the pilot")
                    .scaledFont(16, weight: .semibold, maxScale: 1.25)
                    .foregroundStyle(Color.red)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.plain)
        }
    }

    private func point(_ symbol: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .scaledFont(14, weight: .semibold)
                .foregroundStyle(Theme.gatherAccent)
                .frame(width: 32, height: 32)
                .background(Theme.lilac, in: .rect(cornerRadius: 10))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).scaledFont(16, weight: .semibold, maxScale: 1.25).foregroundStyle(Theme.ink)
                Text(text).scaledFont(14, maxScale: 1.3).foregroundStyle(Theme.gatherText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
