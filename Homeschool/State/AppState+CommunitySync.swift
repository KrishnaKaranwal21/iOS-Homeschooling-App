import Foundation

/// Community on the server: the signed-in parent's profile goes up, other parents and connections come down.
/// Without a server session (the on-device prototype) Community keeps the sample parents.
extension AppState {
    /// Uploads this parent's profile, then refreshes Community and connection requests.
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
        startLiveChats()
        await PushService.register()
        await syncGather()
    }

    /// What other parents see: name, area, about, interests. Off in Settings → Privacy hides it from search.
    func myCommunityProfile(_ me: UUID) -> CommunityService.ProfileRow {
        CommunityService.ProfileRow(
            id: me, displayName: account?.name ?? "", bio: account?.bio ?? "",
            lookingFor: account?.lookingFor ?? [],
            interests: Array(children.reduce(into: Set<String>()) { $0.formUnion($1.interests) }).sorted(),
            place: homeLocation.kind == .area ? homeLocation.name : "",
            city: Self.city(of: homeLocation), country: homeLocation.country.isEmpty ? "India" : homeLocation.country,
            isDiscoverable: preferences.showProfile)
    }

    /// Each child's first name, age, level and interests: no plans, progress or learning data.
    func myCommunityChildren(_ me: UUID) -> [CommunityService.ChildRow] {
        children.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }.map { child in
            CommunityService.ChildRow(
                parentID: me,
                firstName: String(child.name.split(separator: " ").first ?? Substring(child.name)),
                age: child.birthDate.map { AgeRules.age(of: $0, on: .now) },
                level: child.level, interests: child.interests.sorted())
        }
    }

    /// Server profiles as Community cards. Only the area is known, so distance is "near" for the home area and the
    /// areas around it, and far otherwise.
    static func parents(from profiles: [CommunityService.ProfileRow], children: [CommunityService.ChildRow],
                        home: Place) -> [Parent] {
        let near = Set(PlaceCatalog.nearbyNames(around: home).map { $0.lowercased() })
        return profiles.map { row in
            let kids = children.filter { $0.parentID == row.id }
                .map { ParentChild(name: $0.firstName, age: $0.age ?? 0, level: $0.level, interests: $0.interests) }
            let role = kids.isEmpty ? "Homeschooling parent"
                : "Parent to " + kids.map { $0.age > 0 ? "\($0.name), \($0.age)" : $0.name }.joined(separator: " and ")
            let about = row.bio.split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
            var parent = Parent(name: row.displayName, role: role,
                                tags: row.interests.prefix(3).joined(separator: " · "),
                                distanceKm: near.contains(row.place.lowercased()) ? 1 : 50, about: about)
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

    /// "Chennai area, India" → "Chennai"; a city or country place is its own name.
    static func city(of place: Place) -> String {
        switch place.kind {
        case .area: return place.detail.components(separatedBy: " area").first ?? ""
        case .city: return place.name
        default: return ""
        }
    }

    /// Requests sent, connections made, and requests received (shown as notifications to accept or decline).
    func applyConnections(_ rows: [CommunityService.ConnectionRow], me: UUID) {
        requestedParents = Set(rows.filter { $0.requesterID == me && $0.status == "pending" }.map(\.addresseeID))
        connectedParents = Set(rows.filter { $0.status == "accepted" }
            .map { $0.requesterID == me ? $0.addresseeID : $0.requesterID })
        let incoming = rows.filter { $0.addresseeID == me && $0.status == "pending" }
        // Sample people don't exist on the server: drop their requests and chats from the notifications.
        let known = Set(communityParents.map(\.id))
        notifications.removeAll { item in
            switch item.action {
            case .connectionRequest(let id): return !incoming.contains { $0.requesterID == id }
            case .openChat(let id): return !known.contains(id)
            default: return false
            }
        }
        for row in incoming where !notifications.contains(where: { $0.action == .connectionRequest(row.requesterID) }) {
            guard let parent = communityParents.first(where: { $0.id == row.requesterID }) else { continue }
            let note = row.note?.isEmpty == false ? "“\(row.note!)”" : parent.role
            addNotification(AppNotification(symbol: "person.badge.plus", title: "\(parent.firstName) wants to connect",
                                            detail: note, time: "New", isNew: true,
                                            action: .connectionRequest(parent.id)))
        }
    }
}
