import Foundation

/// Community on the server: this parent's profile goes up, other parents and connections come down.
/// When nobody is signed in to the server, Community keeps the sample parents.
extension AppState {
    /// Uploads this parent's profile, then refreshes everything that comes from the server.
    func syncCommunity() async {
        guard let me = AuthService.currentUserID else { return }
        try? await CommunityService.saveProfile(myCommunityProfile(me), mobile: account?.mobile ?? "",
                                                children: myCommunityChildren(me))
        if let fetched = try? await CommunityService.parents() {
            communityParents = Self.parents(from: fetched.profiles, children: fetched.children, home: homeLocation)
        }
        if let rows = try? await CommunityService.connections() {
            applyConnections(rows, me: me)
        }
        await syncChats()
        startLiveUpdates()
        await PushService.register()
        await syncGather()
    }

    // MARK: - This parent's profile

    /// What other parents see. The "show my profile" setting decides whether they can find it.
    func myCommunityProfile(_ me: UUID) -> CommunityService.ProfileRow {
        CommunityService.ProfileRow(
            id: me, displayName: account?.name ?? "", bio: account?.bio ?? "",
            lookingFor: account?.lookingFor ?? [], interests: Set(children.flatMap(\.interests)).sorted(),
            place: homeLocation.kind == .area ? homeLocation.name : "", city: Self.city(of: homeLocation),
            country: homeLocation.country.isEmpty ? "India" : homeLocation.country,
            isDiscoverable: preferences.showProfile)
    }

    /// Each child's first name, age, level and interests: no plans, progress or learning data.
    func myCommunityChildren(_ me: UUID) -> [CommunityService.ChildRow] {
        children.filter { !$0.name.isBlank }.map { child in
            CommunityService.ChildRow(
                parentID: me,
                firstName: String(child.name.split(separator: " ").first ?? Substring(child.name)),
                age: child.birthDate.map { AgeRules.age(of: $0, on: .now) },
                level: child.level, interests: child.interests.sorted())
        }
    }

    /// "Chennai area, India" → "Chennai"; a city or country place is its own name.
    static func city(of place: Place) -> String {
        switch place.kind {
        case .area: return place.detail.components(separatedBy: " area").first ?? ""
        case .city: return place.name
        default: return ""
        }
    }

    // MARK: - Other parents

    /// Server profiles as Community cards. Only a parent's area is known, not the distance, so the home area and the
    /// ones around it count as near and everything else as far.
    static func parents(from profiles: [CommunityService.ProfileRow], children: [CommunityService.ChildRow],
                        home: Place) -> [Parent] {
        let nearbyAreas = Set(PlaceCatalog.nearbyNames(around: home).map { $0.lowercased() })
        return profiles.map { row in
            let kids = children.filter { $0.parentID == row.id }
                .map { ParentChild(name: $0.firstName, age: $0.age ?? 0, level: $0.level, interests: $0.interests) }
            let firstLineOfBio = row.bio.split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
            var parent = Parent(name: row.displayName, role: role(with: kids),
                                tags: row.interests.prefix(3).joined(separator: " · "),
                                distanceKm: nearbyAreas.contains(row.place.lowercased()) ? 1 : 50, about: firstLineOfBio)
            parent.id = row.id
            parent.bio = row.bio
            parent.children = kids
            parent.interests = row.interests
            parent.lookingFor = row.lookingFor
            parent.place = row.place
            parent.city = row.city
            parent.country = row.country
            return parent
        }
    }

    /// For example "Parent to Arya, 13 and Leo".
    private static func role(with kids: [ParentChild]) -> String {
        guard !kids.isEmpty else { return "Homeschooling parent" }
        let names = kids.map { $0.age > 0 ? "\($0.name), \($0.age)" : $0.name }
        return "Parent to " + names.joined(separator: " and ")
    }

    // MARK: - Connections

    /// Takes over the server's connections: requests sent, connections made, and requests received.
    func applyConnections(_ rows: [CommunityService.ConnectionRow], me: UUID) {
        let pending = rows.filter { $0.status == "pending" }
        let accepted = rows.filter { $0.status == "accepted" }
        requestedParents = Set(pending.filter { $0.requesterID == me }.map(\.addresseeID))
        connectedParents = Set(accepted.map { $0.requesterID == me ? $0.addresseeID : $0.requesterID })

        let received = pending.filter { $0.addresseeID == me }
        dropOldNotifications(received: received)
        for request in received { notifyRequest(request) }
    }

    /// Removes requests that are no longer waiting, and everything about the sample parents, who aren't on the server.
    private func dropOldNotifications(received: [CommunityService.ConnectionRow]) {
        let knownParents = Set(communityParents.map(\.id))
        notifications.removeAll { item in
            switch item.action {
            case .connectionRequest(let id): return !received.contains { $0.requesterID == id }
            case .openChat(let id): return !knownParents.contains(id)
            default: return false
            }
        }
    }

    /// Shows a request as a notification to accept or decline, once.
    private func notifyRequest(_ request: CommunityService.ConnectionRow) {
        let action = NotificationAction.connectionRequest(request.requesterID)
        guard !notifications.contains(where: { $0.action == action }),
              let parent = communityParents.first(where: { $0.id == request.requesterID }) else { return }
        let note = request.note ?? ""
        addNotification(AppNotification(symbol: "person.badge.plus", title: "\(parent.firstName) wants to connect",
                                        detail: note.isEmpty ? parent.role : "“\(note)”", time: "New", isNew: true,
                                        action: action))
    }
}
