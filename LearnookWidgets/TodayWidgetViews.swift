import AppIntents
import SwiftUI
import WidgetKit

/// The app's colours, repeated here because the widget is a separate program.
enum WidgetTheme {
    static let ink = Color(hex: 0x1B1D1C)
    static let secondary = Color(hex: 0x6E6E78)
    static let accent = Color(hex: 0x7457C8)
    static let deep = Color(hex: 0x3D2FA0)
    static let lilac = Color(hex: 0xEFEBFC)
    static let background = Color(hex: 0xFAFAF8)
    static let surface = Color.white

    /// Home's four subject colours (`SubjectCardPalette.all`): paper and ink.
    static let subjects: [(paper: Color, ink: Color)] = [
        (Color(hex: 0xEEE7FF), Color(hex: 0x5940A5)),
        (Color(hex: 0xFFE7DD), Color(hex: 0x9B4D3B)),
        (Color(hex: 0xE2F0E7), Color(hex: 0x386553)),
        (Color(hex: 0xFFF1CE), Color(hex: 0x88621E))
    ]

    static func subject(_ tint: Int) -> (paper: Color, ink: Color) { subjects[abs(tint) % subjects.count] }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

struct TodayWidgetView: View {
    let entry: TodayEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            switch family {
            case .accessoryCircular: circular
            case .accessoryRectangular: rectangular
            case .accessoryInline: inline
            case .systemSmall: small
            case .systemLarge: large
            default: medium
            }
        }
        .containerBackground(for: .widget) { WidgetTheme.background }
        .widgetURL(WidgetLink.today(child: entry.child?.id))
    }

    // MARK: Home Screen

    private var small: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                ProgressRing(done: entry.done, total: entry.tasks.count, lineWidth: 6)
                    .frame(width: 54, height: 54)
                Spacer(minLength: 0)
                if let name = entry.name {
                    Text(name).font(.caption.weight(.semibold)).foregroundStyle(WidgetTheme.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 6)
            if let next = entry.next, !entry.isDayOff {
                Text("Next").font(.caption2.weight(.semibold)).foregroundStyle(WidgetTheme.secondary)
                    .textCase(.uppercase)
                Text(next.title).font(.subheadline.weight(.semibold)).foregroundStyle(WidgetTheme.ink)
                    .lineLimit(2).minimumScaleFactor(0.85)
                SubjectTag(task: next).padding(.top, 4)
            } else {
                StatusLine(entry: entry, compact: true)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var medium: some View {
        HStack(spacing: 12) {
            SummaryPanel(entry: entry)
                .frame(width: 96)
            VStack(alignment: .leading, spacing: 6) {
                if entry.tasks.isEmpty || entry.isDayOff {
                    Spacer(minLength: 0)
                    StatusLine(entry: entry, compact: false)
                    Spacer(minLength: 0)
                } else {
                    ForEach(entry.ordered.prefix(3)) { task in
                        TaskRow(task: task, childID: entry.child?.id, showsSubject: false)
                    }
                    if entry.tasks.count > 3 {
                        Text("+\(entry.tasks.count - 3) more").font(.caption2).foregroundStyle(WidgetTheme.secondary)
                            .padding(.leading, 34)
                    }
                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private var large: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                ProgressRing(done: entry.done, total: entry.tasks.count, lineWidth: 6).frame(width: 52, height: 52)
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.name.map { "\($0)’s day" } ?? "Today").font(.title3.bold()).foregroundStyle(WidgetTheme.ink)
                    Text(entry.date, format: .dateTime.weekday(.wide).day().month(.wide))
                        .font(.caption).foregroundStyle(WidgetTheme.secondary)
                }
                Spacer(minLength: 0)
                if let days = entry.child?.daysUntilExam(from: entry.date), days > 0 {
                    ExamBadge(days: days)
                }
            }
            if entry.tasks.isEmpty || entry.isDayOff {
                Spacer(minLength: 0)
                StatusLine(entry: entry, compact: false).frame(maxWidth: .infinity)
                Spacer(minLength: 0)
            } else {
                ProgressView(value: Double(entry.done), total: Double(max(1, entry.tasks.count)))
                    .tint(WidgetTheme.accent)
                Text(progressText).font(.caption.weight(.medium)).foregroundStyle(WidgetTheme.secondary)
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(entry.ordered.prefix(6)) { task in
                        TaskRow(task: task, childID: entry.child?.id, showsSubject: true)
                    }
                }
                if entry.tasks.count > 6 {
                    Text("+\(entry.tasks.count - 6) more in Learnook").font(.caption2).foregroundStyle(WidgetTheme.secondary)
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: Lock Screen

    private var circular: some View {
        Gauge(value: Double(entry.done), in: 0...Double(max(1, entry.tasks.count))) {
            Image(systemName: "checklist")
        } currentValueLabel: {
            if entry.isDayOff { Image(systemName: "bed.double") }
            else if !entry.tasks.isEmpty && entry.done == entry.tasks.count { Image(systemName: "checkmark") }
            else { Text(entry.tasks.isEmpty ? "–" : "\(entry.tasks.count - entry.done)") }
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .widgetAccentable()
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(lockHeadline).font(.headline).widgetAccentable().lineLimit(1)
            if !entry.tasks.isEmpty && !entry.isDayOff {
                ProgressView(value: Double(entry.done), total: Double(max(1, entry.tasks.count)))
                    .widgetAccentable()
            }
            Text(entry.next.map { "Next: \($0.title)" } ?? StatusLine.text(for: entry))
                .font(.caption).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var inline: some View {
        if entry.tasks.isEmpty || entry.isDayOff {
            Text(StatusLine.text(for: entry))
        } else {
            Text("\(entry.done) of \(entry.tasks.count) done" + (entry.name.map { " · \($0)" } ?? ""))
        }
    }

    // MARK: Words

    private var progressText: String {
        let left = entry.minutesLeft
        guard left > 0 else { return "All \(entry.tasks.count) done. Well done!" }
        return "\(entry.done) of \(entry.tasks.count) done · \(Duration.text(left)) left"
    }

    private var lockHeadline: String {
        let who = entry.name.map { " · \($0)" } ?? ""
        if entry.isDayOff { return "Day off" + who }
        if entry.tasks.isEmpty { return "No learning today" }
        let left = entry.tasks.count - entry.done
        return left == 0 ? "All done" + who : "\(left) left" + who
    }
}

// MARK: - Pieces

/// The day's progress as a ring, with "3/5" inside.
struct ProgressRing: View {
    let done: Int
    let total: Int
    let lineWidth: CGFloat
    /// The empty part of the ring; white on the lilac panel so it still shows.
    var track: Color = WidgetTheme.lilac

    var body: some View {
        ZStack {
            Circle().stroke(track, lineWidth: lineWidth)
            Circle().trim(from: 0, to: total == 0 ? 0 : Double(done) / Double(total))
                .stroke(WidgetTheme.accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if total > 0 && done == total {
                Image(systemName: "checkmark").font(.headline.bold()).foregroundStyle(WidgetTheme.accent)
            } else {
                Text(total == 0 ? "–" : "\(done)/\(total)").font(.footnote.bold()).foregroundStyle(WidgetTheme.ink)
                    .minimumScaleFactor(0.6)
            }
        }
        .widgetAccentable()
    }
}

/// The left side of the medium widget: ring, who, and what is left.
struct SummaryPanel: View {
    let entry: TodayEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ProgressRing(done: entry.done, total: entry.tasks.count, lineWidth: 6, track: .white)
                .frame(width: 48, height: 48)
            Spacer(minLength: 0)
            Text(entry.name ?? "Today").font(.subheadline.bold()).foregroundStyle(WidgetTheme.deep).lineLimit(1)
                .minimumScaleFactor(0.8)
            ForEach(details, id: \.self) { line in
                Text(line).font(.caption2).foregroundStyle(WidgetTheme.deep.opacity(0.75)).lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(WidgetTheme.lilac, in: .rect(cornerRadius: 16))
    }

    private var details: [String] {
        var lines: [String]
        if entry.isDayOff { lines = ["Day off"] }
        else if entry.tasks.isEmpty { lines = ["Nothing today"] }
        else if entry.minutesLeft == 0 { lines = ["All done"] }
        else { lines = ["\(Duration.text(entry.minutesLeft)) left"] }
        if let days = entry.child?.daysUntilExam(from: entry.date), days > 0 { lines.append("Exams in \(days)d") }
        return lines
    }
}

/// One task: a tick button, the subject's icon in its colour, the title and minutes.
struct TaskRow: View {
    let task: WidgetSnapshot.Task
    let childID: UUID?
    /// Large widget: the subject under the title and the minutes on the right. Medium has room for the title only.
    let showsSubject: Bool

    var body: some View {
        HStack(spacing: 8) {
            if let childID {
                Button(intent: ToggleTaskIntent(taskID: task.id, childID: childID)) {
                    Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(task.isDone ? WidgetTheme.accent : WidgetTheme.secondary.opacity(0.7))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(task.isDone ? "Mark \(task.title) not done" : "Mark \(task.title) done")
            }
            let colours = WidgetTheme.subject(task.tint)
            Image(systemName: task.symbol)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(colours.ink)
                .frame(width: 22, height: 22)
                .background(colours.paper, in: .rect(cornerRadius: 6))
            VStack(alignment: .leading, spacing: 0) {
                Text(task.title).font(showsSubject ? .subheadline.weight(.medium) : .footnote.weight(.medium))
                    .lineLimit(1)
                    .strikethrough(task.isDone)
                    .foregroundStyle(task.isDone ? WidgetTheme.secondary : WidgetTheme.ink)
                if showsSubject {
                    Text(task.isRevision ? "\(task.subject) · Revision" : task.subject)
                        .font(.caption2).foregroundStyle(WidgetTheme.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            if showsSubject {
                Text("\(task.minutes) min").font(.caption2.weight(.medium)).foregroundStyle(WidgetTheme.secondary)
            }
        }
        .opacity(task.isDone ? 0.75 : 1)
    }
}

/// The subject of a task as a small coloured tag.
struct SubjectTag: View {
    let task: WidgetSnapshot.Task

    var body: some View {
        let colours = WidgetTheme.subject(task.tint)
        Label(task.isRevision ? "Revision" : task.subject, systemImage: task.symbol)
            .font(.caption2.weight(.semibold))
            .lineLimit(1)
            .foregroundStyle(colours.ink)
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(colours.paper, in: .capsule)
    }
}

/// Days to the exam as a small badge.
struct ExamBadge: View {
    let days: Int

    var body: some View {
        VStack(spacing: 0) {
            Text("\(days)").font(.headline.bold()).foregroundStyle(WidgetTheme.deep)
            Text("days to exams").font(.system(size: 9, weight: .semibold)).foregroundStyle(WidgetTheme.deep.opacity(0.75))
        }
        .padding(.horizontal, 8).padding(.vertical, 5)
        .background(WidgetTheme.lilac, in: .rect(cornerRadius: 10))
    }
}

/// What to say when there is no list: day off, nothing planned, all done, or no child yet.
struct StatusLine: View {
    let entry: TodayEntry
    let compact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: symbol).font(compact ? .title3 : .title2).foregroundStyle(WidgetTheme.accent)
            Text(Self.text(for: entry)).font(compact ? .subheadline.weight(.semibold) : .headline)
                .foregroundStyle(WidgetTheme.ink).lineLimit(3).minimumScaleFactor(0.85)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var symbol: String {
        if !entry.hasApp || entry.child == nil { return "person.crop.circle.badge.plus" }
        if entry.isDayOff { return "bed.double" }
        if entry.tasks.isEmpty { return "sun.max" }
        return "checkmark.seal.fill"
    }

    static func text(for entry: TodayEntry) -> String {
        guard entry.hasApp, entry.child != nil else { return "Open Learnook to set up a child." }
        if entry.isDayOff { return "Day off. Rest well." }
        if entry.tasks.isEmpty { return "No learning today." }
        return "All done today. Well done!"
    }
}

enum Duration {
    /// "45 min", "1h 30m".
    static func text(_ minutes: Int) -> String {
        guard minutes >= 60 else { return "\(minutes) min" }
        let rest = minutes % 60
        return rest == 0 ? "\(minutes / 60)h" : "\(minutes / 60)h \(rest)m"
    }
}
