import AppIntents
import SwiftUI
import WidgetKit

/// The app's colours, repeated here because the widget is a separate program.
enum WidgetTheme {
    static let ink = Color(red: 0x1B / 255, green: 0x1D / 255, blue: 0x1C / 255)
    static let secondary = Color(red: 0x6E / 255, green: 0x6E / 255, blue: 0x78 / 255)
    static let accent = Color(red: 0x74 / 255, green: 0x57 / 255, blue: 0xC8 / 255)
    static let lilac = Color(red: 0xEF / 255, green: 0xEB / 255, blue: 0xFC / 255)
    static let background = Color(red: 0xFA / 255, green: 0xFA / 255, blue: 0xF8 / 255)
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
            default: list(limit: family == .systemLarge ? 6 : 2)
            }
        }
        .containerBackground(for: .widget) { WidgetTheme.background }
    }

    // MARK: Lock Screen

    private var circular: some View {
        Gauge(value: Double(entry.done), in: 0...Double(max(1, entry.tasks.count))) {
            Image(systemName: "checklist")
        } currentValueLabel: {
            Text(entry.tasks.isEmpty ? "–" : "\(entry.tasks.count - entry.done)")
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .widgetAccentable()
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(headline).font(.headline).widgetAccentable()
            Text(nextLine).font(.caption).lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var inline: some View {
        Text(entry.tasks.isEmpty ? headline : "\(entry.done) of \(entry.tasks.count) done · \(entry.child?.name ?? "")")
    }

    // MARK: Home Screen

    private var small: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                ring.frame(width: 44, height: 44)
                Spacer()
                Image(systemName: "book.pages").foregroundStyle(WidgetTheme.accent)
            }
            Spacer(minLength: 0)
            Text(entry.child?.name ?? "Learnook").font(.caption.bold()).foregroundStyle(WidgetTheme.secondary)
            Text(nextLine).font(.subheadline.weight(.semibold)).foregroundStyle(WidgetTheme.ink)
                .lineLimit(3).minimumScaleFactor(0.85).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func list(limit: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                ring.frame(width: 32, height: 32)
                VStack(alignment: .leading, spacing: 0) {
                    Text(entry.child.map { "\($0.name)’s day" } ?? "Learnook").font(.headline).foregroundStyle(WidgetTheme.ink)
                    Text(subline).font(.caption).foregroundStyle(WidgetTheme.secondary)
                }
                Spacer(minLength: 0)
            }
            if entry.tasks.isEmpty || entry.isDayOff {
                Spacer(minLength: 0)
                Text(nextLine).font(.subheadline).foregroundStyle(WidgetTheme.secondary)
                Spacer(minLength: 0)
            } else {
                // What is left comes first, so the few rows a widget has are the ones worth ticking.
                ForEach((entry.tasks.filter { !$0.isDone } + entry.tasks.filter(\.isDone)).prefix(limit)) { task in row(task) }
                if entry.tasks.count > limit {
                    Text("+\(entry.tasks.count - limit) more").font(.caption).foregroundStyle(WidgetTheme.secondary)
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func row(_ task: WidgetSnapshot.Task) -> some View {
        HStack(spacing: 8) {
            if let child = entry.child {
                Button(intent: ToggleTaskIntent(taskID: task.id, childID: child.id)) {
                    Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(task.isDone ? WidgetTheme.accent : WidgetTheme.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(task.isDone ? "Mark \(task.title) not done" : "Mark \(task.title) done")
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(task.title).font(.subheadline.weight(.medium)).lineLimit(1)
                    .strikethrough(task.isDone).foregroundStyle(task.isDone ? WidgetTheme.secondary : WidgetTheme.ink)
                Text(task.isRevision ? "\(task.subject) · Revision" : task.subject)
                    .font(.caption2).foregroundStyle(WidgetTheme.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
            Text("\(task.minutes) min").font(.caption2).foregroundStyle(WidgetTheme.secondary)
        }
    }

    private var ring: some View {
        ZStack {
            Circle().stroke(WidgetTheme.lilac, lineWidth: 5)
            Circle().trim(from: 0, to: entry.tasks.isEmpty ? 0 : Double(entry.done) / Double(entry.tasks.count))
                .stroke(WidgetTheme.accent, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(entry.tasks.isEmpty ? "–" : "\(entry.done)/\(entry.tasks.count)")
                .font(.caption2.bold()).foregroundStyle(WidgetTheme.ink).minimumScaleFactor(0.6)
        }
    }

    // MARK: Words

    private var headline: String {
        guard entry.hasApp else { return "Learnook" }
        if entry.isDayOff { return "Day off" }
        if entry.tasks.isEmpty { return "No learning today" }
        return entry.done == entry.tasks.count ? "All done today" : "\(entry.tasks.count - entry.done) tasks left"
    }

    private var subline: String {
        var parts = [entry.tasks.isEmpty ? "No tasks today" : "\(entry.done) of \(entry.tasks.count) done"]
        if let days = entry.child?.daysUntilExam(from: entry.date), days > 0 { parts.append("Exams in \(days) days") }
        return parts.joined(separator: " · ")
    }

    private var nextLine: String {
        guard entry.hasApp, entry.child != nil else { return "Open Learnook to set up a child." }
        if entry.isDayOff { return "Rest well." }
        if entry.tasks.isEmpty { return "No learning today." }
        guard let next = entry.next else { return "All done. Well done!" }
        return "Next: \(next.title)"
    }
}
