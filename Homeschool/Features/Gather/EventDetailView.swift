import SwiftUI

struct EventDetailView: View {
    let event: Event
    @Environment(AppState.self) var state
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State var showConfirmation = false
    @State var showReportQuestion = false
    @State var reportedQuestionID = UUID()
    @State var showContactHost = false
    @State var showOrganizerBanner = true
    @State var expandedAbout = false
    @State var expandedFAQs = false
    @State var descriptionFullHeight: CGFloat = 0
    @State var descriptionPreviewHeight: CGFloat = 0
    @State var showReport = false
    @State var reportSaved = false
    @State var reportNoticePending = false
    @State var expandedQuestions = false
    @State var hosting = HostEventFlow()

    var current: Event { state.latest(event) }
    var myQuestions: [EventQuestion] { current.questions.filter(\.askedByMe) }

    var body: some View {
        
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    if showOrganizerBanner && !current.isHostedByMe {
                        EventHostBanner {
                            hosting.start(missing: state.missingProfileItems)
                        } onClose: {
                            showOrganizerBanner = false
                        }
                        .padding(.top, 14)
                    }
                    EventWaveCover(event: current)
                        .accessibilityHidden(true)
                    EventSummary(event: current)
                    organizerCard
                    descriptionSection
                    if current.isHostedByMe {
                        hostPanel(proxy)
                        hostQuestionsSection.id("questions")
                    }
                    faqSection
                    if !current.isHostedByMe && !myQuestions.isEmpty {
                        DisclosureGroup(isExpanded: $expandedQuestions) { myQuestionsSection } label: {
                            Text("Your questions").font(.headline).foregroundStyle(Theme.ink)
                        }
                        .tint(Theme.accent).id("myQuestions")
                    }
                    EventLocationSection(event: current)
                    EventPhotosSection(event: current)
                    if !current.isHostedByMe{
                        reportButton
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 12)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
            .background(Theme.background.ignoresSafeArea())
            .scrollBlurHeader { EventPageHeader(event: current) }
            .safeAreaInset(edge: .bottom, spacing: 0) { attendanceBar(proxy) }
            .navigationBarBackButtonHidden(true)
            .toolbarVisibility(.hidden, for: .navigationBar)
            .hidesTabBar()
            .fullScreenCover(isPresented: $showConfirmation) { GatherConfirmationSheet(event: current) }
            .sheet(isPresented: $showContactHost) { ContactHostSheet(event: current) }
            .sheet(isPresented: $showReport, onDismiss: {
                if reportNoticePending {
                    reportNoticePending = false
                    reportSaved = true
                }
            }) {
                ReportEventSheet(event: current) {
                    reportNoticePending = true
                    showReport = false
                }
            }
            .alert("Report saved", isPresented: $reportSaved) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Your report has been saved on this device.")
            }
            .hostEventFlow($hosting)
            .task {
                guard state.scrollEventToQuestions else { return }
                state.scrollEventToQuestions = false
                expandedQuestions = true
                try? await Task.sleep(for: .milliseconds(350))
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                    proxy.scrollTo(current.isHostedByMe ? "questions" : "myQuestions", anchor: .top)
                }
            }
            .reportDialog(isPresented: $showReportQuestion, subject: "this question", target: .question,
                          id: reportedQuestionID)
        }
    }

    func attendanceBar(_ proxy: ScrollViewProxy) -> some View {
        HStack(spacing: 16) {
            Text(current.isHostedByMe ? "Hosting" : current.priceText)
                .scaledFont(17, weight: .semibold, maxScale: 1.2).foregroundStyle(Theme.ink)
                .lineLimit(1).minimumScaleFactor(0.75).padding(.leading, 18)
            Spacer(minLength: 0)
            if current.isHostedByMe {
                Button("Questions") {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { proxy.scrollTo("questions", anchor: .top) }
                }.buttonStyle(EventAttendButtonStyle())
            } else if current.isRegistered {
                Button { showConfirmation = true } label: { Label("Going", systemImage: "checkmark") }
                    .buttonStyle(EventAttendButtonStyle())
            } else {
                NavigationLink {
                    RegistrationView(event: current).toolbarVisibility(.visible, for: .navigationBar)
                } label: { Text("Register") }
                .buttonStyle(EventAttendButtonStyle())
            }
        }
        .padding(6)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Theme.ink.opacity(0.12), lineWidth: 1))
        .shadow(color: .black.opacity(0.12), radius: 16, y: 5)
        .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 8)
    }
}
