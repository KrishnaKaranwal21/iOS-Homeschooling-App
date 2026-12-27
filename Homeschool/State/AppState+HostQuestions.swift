import Foundation

/// Questions between families and event hosts. They are kept on the event's page, not in Chats.
///
/// Real questions and answers go through the server. When nobody is signed in there, the other side is made up a few
/// seconds later, so the feature can still be tried.
extension AppState {
    // MARK: - Asking and answering

    /// The parent asks an event's host a question.
    func askHost(of eventID: Event.ID, text: String) {
        guard !text.isBlank, let index = events.firstIndex(where: { $0.id == eventID }) else { return }
        let question = EventQuestion(asker: account?.name ?? "You", text: text.trimmed, date: .now, askedByMe: true)
        events[index].questions.append(question)
        if let me = AuthService.currentUserID {
            let row = GatherService.QuestionRow(id: question.id, eventID: eventID, askerID: me,
                                                askerName: account?.name ?? "", question: question.text, answer: nil,
                                                createdAt: nil)
            Task { try? await GatherService.ask(row) }
        } else {
            simulateHostAnswer(eventID: eventID, questionID: question.id)
        }
    }

    /// The host answers a family's question. With `publish`, it also joins the event's public FAQs.
    func answerQuestion(_ questionID: EventQuestion.ID, on eventID: Event.ID, answer: String, publish: Bool) {
        guard !answer.isBlank,
              let eventIndex = events.firstIndex(where: { $0.id == eventID }),
              let questionIndex = events[eventIndex].questions.firstIndex(where: { $0.id == questionID }) else { return }
        let text = answer.trimmed
        var event = events[eventIndex]
        event.questions[questionIndex].answer = text
        if publish {
            event.faqs.append(EventFAQ(question: event.questions[questionIndex].text, answer: text))
        }
        events[eventIndex] = event

        guard AuthService.currentUserID != nil else { return }
        let faqs = event.faqs
        Task {
            try? await GatherService.answer(questionID, with: text)
            if publish { try? await GatherService.updateFAQs(of: eventID, to: faqs) }
        }
    }

    /// Events this parent hosts that still have questions waiting for an answer.
    var hostedEventsWithQuestions: [Event] {
        events.filter { $0.isHostedByMe && $0.unansweredCount > 0 }
    }

    // MARK: - Telling the parent

    /// A family asked this parent, the host, a question. Shows a pop-up and a notification.
    func receiveQuestion(eventID: Event.ID, from asker: String, text: String) {
        guard let index = events.firstIndex(where: { $0.id == eventID }) else { return }
        let question = EventQuestion(asker: asker, text: text, date: .now)
        events[index].questions.append(question)
        let event = events[index]
        notifyNewQuestion(question, on: event)
        showGatherPopup(AppPopup(title: "A new question", headline: "\(asker) asked about “\(event.title)”",
                                 detail: "\(event.unansweredCount) waiting for your answer",
                                 message: "Families like quick replies. Answer when you have a moment.",
                                 buttonTitle: "View question", action: .openEventQuestions(eventID)))
    }

    /// The host answered a question this parent asked. Shows a pop-up and a notification.
    func receiveAnswer(eventID: Event.ID, questionID: EventQuestion.ID, answer: String) {
        guard let eventIndex = events.firstIndex(where: { $0.id == eventID }),
              let questionIndex = events[eventIndex].questions.firstIndex(where: { $0.id == questionID }) else { return }
        events[eventIndex].questions[questionIndex].answer = answer
        let event = events[eventIndex]
        notifyAnswer(on: event)
        showGatherPopup(AppPopup(title: "You got an answer", headline: "\(event.host) replied",
                                 detail: "About “\(event.title)”", message: "See the answer on the event page.",
                                 buttonTitle: "View answer", action: .openEventQuestions(eventID)))
    }

    func notifyNewQuestion(_ question: EventQuestion, on event: Event) {
        addNotification(AppNotification(symbol: "bubble.left.and.text.bubble.right", title: "New question on \(event.title)",
                                        detail: "\(question.asker): “\(question.text)”", time: "Just now", isNew: true,
                                        action: .openEventQuestions(event.id)))
    }

    func notifyAnswer(on event: Event) {
        addNotification(AppNotification(symbol: "checkmark.bubble", title: "\(event.host) answered your question",
                                        detail: "About “\(event.title)”", time: "Just now", isNew: true,
                                        action: .openEventQuestions(event.id)))
    }

    /// Pop-ups appear only in the main app, and only when the family wants to hear about gatherings.
    private func showGatherPopup(_ newPopup: AppPopup) {
        guard stage == .main, preferences.notifyGatherings else { return }
        popup = newPopup
    }

    // MARK: - Made-up replies

    // TODO: Prototype only. Remove both once every parent signs in to the server.

    private func simulateHostAnswer(eventID: Event.ID, questionID: EventQuestion.ID) {
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(8))
            self?.receiveAnswer(eventID: eventID, questionID: questionID,
                                answer: "Thanks for asking! Yes, that works. Message us here if you need anything else.")
        }
    }

    func simulateIncomingQuestion(for eventID: Event.ID) {
        let questions = ["Is there parking near the entrance?", "Can my 6 year old join?", "Do we need to bring anything?"]
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(15))
            guard let self else { return }
            let asker = communityParents.randomElement()?.firstName ?? "A parent"
            receiveQuestion(eventID: eventID, from: asker, text: questions.randomElement() ?? questions[0])
        }
    }
}
