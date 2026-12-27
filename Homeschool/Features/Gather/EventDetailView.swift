import SwiftUI

/// The page of one event. Families read about it, ask the host a question and register. The host sees how many families
/// are coming and answers their questions.
struct EventDetailView: View {
    let event: Event

    /// The parts of the page that buttons and notifications scroll to.
    private enum Part { case hostQuestions, myQuestions }

    @Environment(AppState.self) private var state
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showBanner = true
    @State private var hosting = HostEventFlow()
    @State private var showContactHost = false
    @State private var showMyQuestions = false
    @State private var showReportQuestion = false
    @State private var reportedQuestionID = UUID()

    var body: some View {
        // Questions, answers and photos can arrive while the page is open.
        let event = state.latest(event)
        ScrollViewReader { proxy in
            ScrollView {
                sections(event, proxy)
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                    .padding(.bottom, 12)
                    .frame(maxWidth: 680)
                    .frame(maxWidth: .infinity)
            }
            .background(Theme.background.ignoresSafeArea())
            .scrollBlurHeader { EventPageHeader(event: event) }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                EventAttendanceBar(event: event) { scroll(proxy, to: .hostQuestions, duration: 0.2) }
            }
            .navigationBarBackButtonHidden(true)
            .toolbarVisibility(.hidden, for: .navigationBar)
            .hidesTabBar()
            .hostEventFlow($hosting)
            .sheet(isPresented: $showContactHost) { ContactHostSheet(event: event) }
            .reportDialog(isPresented: $showReportQuestion, subject: "this question", target: .question,
                          id: reportedQuestionID)
            // A notification about a question opens the page at the questions.
            .task {
                guard state.scrollEventToQuestions else { return }
                state.scrollEventToQuestions = false
                showMyQuestions = true
                try? await Task.sleep(for: .milliseconds(350))
                scroll(proxy, to: event.isHostedByMe ? .hostQuestions : .myQuestions, duration: 0.25)
            }
        }
    }

    private func scroll(_ proxy: ScrollViewProxy, to part: Part, duration: Double) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: duration)) {
            proxy.scrollTo(part, anchor: .top)
        }
    }

    private func sections(_ event: Event, _ proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 28) {
            if showBanner && !event.isHostedByMe {
                EventHostBanner {
                    hosting.start(missing: state.missingProfileItems)
                } onClose: {
                    showBanner = false
                }
                .padding(.top, 14)
            }
            EventWaveCover(event: event)
                .accessibilityHidden(true)
            EventSummary(event: event)
            EventInfoCard(title: event.host,
                          subtitle: event.isHostedByMe ? "You’re organizing this event" : event.hostRole) {
                Text(event.host.initials).scaledFont(20, weight: .bold, maxScale: 1.2)
            }
            .accessibilityElement(children: .combine)
            EventDescription(event: event)
            if event.isHostedByMe {
                EventHostPanel(event: event) {
                    withAnimation { proxy.scrollTo(Part.hostQuestions, anchor: .top) }
                }
                EventHostQuestions(event: event) { questionID in
                    reportedQuestionID = questionID
                    showReportQuestion = true
                }
                .id(Part.hostQuestions)
            }
            EventFAQSection(event: event) { showContactHost = true }
            if !event.isHostedByMe { myQuestions(event) }
            EventLocationSection(event: event)
            EventPhotosSection(event: event)
            if !event.isHostedByMe { EventReportCard(event: event) }
        }
    }

    @ViewBuilder private func myQuestions(_ event: Event) -> some View {
        let questions = event.questions.filter(\.askedByMe).sorted { $0.date > $1.date }
        if !questions.isEmpty {
            DisclosureGroup(isExpanded: $showMyQuestions) {
                EventMyQuestions(questions: questions, host: event.host) { showContactHost = true }
            } label: {
                Text("Your questions").font(.headline).foregroundStyle(Theme.ink)
            }
            .tint(Theme.accent)
            .id(Part.myQuestions)
        }
    }
}
