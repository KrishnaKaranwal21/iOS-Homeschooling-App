import Foundation

/// The conversations a returning parent finds in Chats when nobody is signed in to the server.
// TODO: Prototype only. Delete this file once every parent signs in to the server.
enum SampleChats {
    static func conversations() -> [ChatThread] {
        [
            ChatThread(title: "Sara Patel", about: "Mum to Arya, 13", messages: [
                me("Hi Sara! I’m Asha. I spotted your profile in the homeschooling community and thought I’d say hello. We’re new here – would love to connect!", at(0, 9, 8)),
                them("Hi Asha! Nice to meet you. Homeschooling can feel quiet sometimes, so it’s great to connect with someone local.", at(0, 9, 10)),
                me("Exactly! We just moved here and I’m still finding our rhythm. Do you have a favorite park or meetup spot nearby?", at(0, 9, 12)),
                them("We love the library on Fridays and the nature walk by the creek on Wednesdays. Both are super chill for kids.", at(0, 9, 14)),
                them("Arya is excited to show Maya her telescope!", at(0, 9, 33)),
                them("Shall we meet by the café at 10?", at(0, 9, 36))
            ], unreadCount: 2),

            ChatThread(title: "Oakwood homeschool circle", isGroup: true,
                       members: ["Emma", "Priya", "Daniel", "Neha", "Kiran"], messages: [
                them("Who’s up for the park on Saturday?", at(0, 9, 2), from: "Priya"),
                them("Count us in!", at(0, 9, 8), from: "Neha"),
                them("Me too. Should we plan a picnic?", at(0, 9, 14), from: "Daniel"),
                them("Yes please, the kids will love it.", at(0, 9, 19), from: "Kiran"),
                them("I’ll bring the picnic blanket!", at(0, 9, 24), from: "Emma")
            ], unreadCount: 5),

            ChatThread(title: "Curious Minds Club", isGroup: true,
                       members: ["Leo", "Mira", "Sam", "Anita"], messages: [
                them("Sharing the photos from Thursday’s session.", at(0, 8, 41), from: "Mira"),
                them("The kids loved the volcano!", at(0, 8, 49), from: "Anita"),
                them("The moon experiment was a hit", at(0, 8, 58), from: "Leo")
            ], unreadCount: 3),

            ChatThread(title: "James Wilson", about: "Dad to Noah, 9", messages: [
                me("Hi James, we have two spots left at the nature walk.", at(0, 8, 5)),
                them("Thanks! Noah can’t wait to join you.", at(0, 8, 12))
            ]),

            ChatThread(title: "Nature explorers", isGroup: true, members: ["Nina", "Rohan", "Kavya"], messages: [
                me("Meeting at the main gate at 9. Bring water!", at(1, 18, 20)),
                them("A little rain won’t stop us 🌿", at(1, 18, 45), from: "Nina")
            ], isMuted: true),

            ChatThread(title: "Amelia Chen", about: "Mum to Ivy, 6", messages: [
                them("Have you read The Wild Robot with Maya yet?", at(1, 17, 10)),
                me("That book is on our list now!", at(1, 17, 30))
            ]),

            ChatThread(title: "The Friday families", isGroup: true, members: ["Sara", "Daniel", "Preeti"], messages: [
                them("Library trip again this Friday?", at(3, 15, 5), from: "Preeti"),
                me("See you all next week!", at(3, 15, 40))
            ])
        ]
    }

    private static func me(_ text: String, _ date: Date, _ status: MessageStatus = .read) -> ChatMessage {
        ChatMessage(text: text, date: date, isMine: true, status: status)
    }

    private static func them(_ text: String, _ date: Date, from sender: String? = nil) -> ChatMessage {
        ChatMessage(text: text, date: date, isMine: false, sender: sender)
    }

    /// A time on an earlier day, or today for 0 days ago.
    private static func at(_ daysAgo: Int, _ hour: Int, _ minute: Int) -> Date {
        let calendar = Calendar.current
        let day = calendar.adding(days: -daysAgo, to: calendar.startOfDay(for: .now))
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
    }
}
