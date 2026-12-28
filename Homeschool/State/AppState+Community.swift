import SwiftUI

/// Connections with other parents, notifications, and opening what a notification points to.
extension AppState {
    // MARK: - This family's own profile

    /// The community profile as other parents see it, for the preview in Profile.
    var ownCommunityProfile: Parent {
        let namedChildren = children.filter { !$0.name.isBlank }.map { child in
            ParentChild(name: child.name, age: child.age ?? 0, level: Curriculum.displayName(for: child.level),
                        interests: CommunityOptions.interests.filter(child.interests.contains))
        }
        return Parent(name: parentName, role: "", tags: "", distanceKm: 0, about: "", bio: account?.bio ?? "",
                      children: namedChildren, lookingFor: account?.lookingFor ?? [], place: homeLocation.name)
    }

    /// What the family's children like, to find parents who like it too.
    var familyInterests: Set<String> { children.reduce(into: []) { $0.formUnion($1.interests) } }

    // MARK: - Connections

    func connection(with parent: Parent) -> ParentConnection {
        if connectedParents.contains(parent.id) { return .connected }
        return requestedParents.contains(parent.id) ? .requested : .notAsked
    }

    /// Asks another parent to connect. Returns false when they were already asked or are already connected.
    @discardableResult
    func sendRequest(to parent: Parent, note: String = "") -> Bool {
        guard connection(with: parent) == .notAsked else { return false }
        let introduction = String(note.trimmed.prefix(300))
        requestedParents.insert(parent.id)
        requestIntroductions[parent.id] = introduction
        if AuthService.currentUserID != nil {
            Task { try? await CommunityService.request(to: parent.id, note: introduction) }
        }
        return true
    }

    /// Takes back a request that hasn't been answered yet.
    func withdrawRequest(to parent: Parent) {
        requestedParents.remove(parent.id)
        requestIntroductions.removeValue(forKey: parent.id)
        if AuthService.currentUserID != nil {
            Task { try? await CommunityService.remove(with: parent.id) }
        }
    }

    /// Accepts another parent's request. Returns the chat to open.
    @discardableResult
    func acceptRequest(from parentID: Parent.ID) -> ChatThread.ID? {
        guard let parent = communityParents.first(where: { $0.id == parentID }) else { return nil }
        connectedParents.insert(parentID)
        if AuthService.currentUserID != nil {
            Task { try? await CommunityService.answer(from: parentID, accept: true) }
        }
        notifications.removeAll { $0.action == .connectionRequest(parentID) }
        addNotification(AppNotification(symbol: "bubble.left", title: "You and \(parent.firstName) are connected",
                                        detail: "Say hello.", time: "Just now", isNew: false,
                                        action: .openChat(parentID)))
        return chats.startChat(with: parent)
    }

    func declineRequest(from parentID: Parent.ID) {
        notifications.removeAll { $0.action == .connectionRequest(parentID) }
        if AuthService.currentUserID != nil {
            Task { try? await CommunityService.answer(from: parentID, accept: false) }
        }
    }

    /// Blocks a parent: they disappear from Community, and their chat is marked as blocked. On the server the two no
    /// longer see each other.
    func block(_ parent: Parent) {
        communityParents.removeAll { $0.id == parent.id }
        connectedParents.remove(parent.id)
        requestedParents.remove(parent.id)
        if let chat = chats.threads.first(where: { $0.partnerID == parent.id }), !chat.isBlocked {
            chats.toggleBlock(chat.id)       // also blocks on the server
        } else {
            Task { try? await SafetyService.block(parent.id) }
        }
    }

    // MARK: - Notifications

    /// The notifications the family chose to see in Settings.
    var visibleNotifications: [AppNotification] {
        notifications.filter { item in
            switch item.action {
            case .connectionRequest: return preferences.notifyCommunity && preferences.showProfile
            case .openChat: return preferences.notifyChats
            case .openEvent, .openEventQuestions: return preferences.notifyGatherings
            case .none: return item.symbol == "bubble.left" ? preferences.notifyChats : true
            }
        }
    }

    var unreadNotificationCount: Int { visibleNotifications.filter(\.isNew).count }

    func markRead(_ id: AppNotification.ID) {
        guard let index = notifications.firstIndex(where: { $0.id == id }), notifications[index].isNew else { return }
        notifications[index].isNew = false
    }

    /// Adds a notification at the top of the list.
    func addNotification(_ item: AppNotification) {
        notifications.insert(item, at: 0)
    }

    // MARK: - Opening

    /// Opens what a notification or pop-up points to: an event, its questions or a chat.
    func open(_ action: NotificationAction, openTab: (AppTab) -> Void) {
        switch action {
        case .none, .connectionRequest:
            break
        case .openEvent(let id):
            showEvent(id, questions: false, openTab: openTab)
        case .openEventQuestions(let id):
            showEvent(id, questions: true, openTab: openTab)
        case .openChat(let parentID):
            guard let parent = communityParents.first(where: { $0.id == parentID }) else { return }
            openChat(chats.startChat(with: parent), openTab: openTab)
        }
    }

    /// Opens a chat in the Chats tab.
    func openChat(_ id: ChatThread.ID, openTab: (AppTab) -> Void) {
        chats.pendingOpenID = id
        openTab(.chats)
    }

    /// Opens an event's page in Gather. With `questions`, the page scrolls to the questions.
    func showEvent(_ id: Event.ID, questions: Bool, openTab: (AppTab) -> Void) {
        guard let event = events.first(where: { $0.id == id }) else { return }
        scrollEventToQuestions = questions
        gatherPath = NavigationPath([event])
        openTab(.gather)
    }
}
