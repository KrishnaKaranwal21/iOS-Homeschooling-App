/// The SF Symbol beside each subject on the setup page.
enum SubjectIcon {
    private static let symbols: [String: String] = [
        "Mathematics": "function", "Basic Mathematics": "function",
        "Science": "testtube.2", "Science & Technology": "testtube.2",
        "Social Science": "globe", "English": "book",
        "Environmental Studies (EVS)": "leaf", "Environmental Science": "leaf",
        "Computer Skills": "desktopcomputer", "Basic Computing": "desktopcomputer",
        "Computer Science": "desktopcomputer", "Data Entry Operations": "keyboard",
        "Creative Crafts": "scissors", "Cutting & Tailoring": "scissors",
        "Basic Agriculture": "camera.macro", "Vermicomposting": "leaf.arrow.circlepath",
        "Basic Electrician & Plumbing": "wrench.and.screwdriver", "Carpentry": "hammer",
        "Solar Energy Technician": "sun.max", "Yoga": "figure.mind.and.body",
        "Yoga & Health": "figure.mind.and.body", "Painting": "paintbrush",
        "Economics": "chart.line.uptrend.xyaxis", "Business Studies": "briefcase",
        "Accountancy": "dollarsign.circle", "Home Science": "house", "Psychology": "brain.head.profile",
        "Physics": "atom", "Chemistry": "flask", "Biology": "leaf", "Geography": "map",
        "History": "clock.arrow.circlepath", "Political Science": "building.columns",
        "Sociology": "person.3", "Introduction to Law": "scalemass", "Tourism": "airplane",
        "Mass Communication": "megaphone", "Library & Information Science": "books.vertical",
        "Bakery & Confectionery": "birthday.cake", "Indian Culture & Heritage": "building.columns",
        "Certificate in Desktop Publishing": "doc.richtext"
    ]

    static func symbol(for name: String, groupId: String) -> String {
        symbols[name] ?? (groupId.hasPrefix("lang") ? "character.book.closed" : "book.closed")
    }
}
