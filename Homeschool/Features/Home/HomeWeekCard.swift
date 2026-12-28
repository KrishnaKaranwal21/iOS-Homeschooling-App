import SwiftUI

/// The pink card at the top of Home: the child's programme and a tile for each learning day.
struct HomeWeekCard: View {
    let child: Child
    let plan: WeeklyPlan
    let today: Date
    /// The day learning starts, while it is still ahead.
    let startsLater: Date?
    /// "Why this plan", once Smart planning has learned enough about the child.
    let planNote: String?
    let motion: Animation
    @Binding var selectedDate: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(child.programmeText).scaledFont(14, weight: .medium, maxScale: 1.2)
                .lineLimit(1).minimumScaleFactor(0.75)
                .padding(.horizontal, 12).padding(.vertical, 5)
                .background(Theme.surface, in: Capsule())
            if !plan.days.isEmpty {
                dayTiles
            } else if let startsLater {
                Text("Learning starts \(startsLater.formatted(.dateTime.weekday(.wide).day().month(.wide))).")
                    .bodyText().padding(.vertical, 12)
            } else {
                Text("A little room to find your rhythm.").bodyText().padding(.vertical, 12)
            }
            Text("\(plan.days.count) learning days")
                .scaledFont(11, maxScale: 1.25)
                .foregroundStyle(Theme.warmText)
                .frame(maxWidth: .infinity, alignment: .leading).frame(minHeight: 32)
            if let planNote { note(planNote) }
            if !Calendar.current.isDate(selectedDate, inSameDayAs: today) {
                Button("Back to today") { withAnimation(motion) { selectedDate = today } }
                    .scaledFont(12, weight: .medium, maxScale: 1.2)
                    .foregroundStyle(Theme.warmText).buttonStyle(.plain)
                    .frame(maxWidth: .infinity, minHeight: 32)
                    .accessibilityIdentifier("home.backToToday")
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.pink, in: .rect(cornerRadius: 28))
        .overlay(alignment: .topTrailing) { mascot }
    }

    private var dayTiles: some View {
        GeometryReader { geometry in
            let tileWidth = DayTile.width(dayCount: plan.days.count, rowWidth: geometry.size.width)
            let selectedDay = plan.day(for: selectedDate)
            ScrollViewReader { scrollProxy in
                ScrollView(.horizontal) {
                    HStack(spacing: DayTile.spacing) {
                        ForEach(Array(plan.days.enumerated()), id: \.element) { index, day in
                            let date = plan.date(for: day)
                            DayTile(day: day, minutes: plan.minutes(on: day), index: index, width: tileWidth,
                                    isSelected: Calendar.current.isDate(date, inSameDayAs: selectedDate)) {
                                withAnimation(motion) { selectedDate = date }
                            }
                            .accessibilityIdentifier("home.day.\(day)")
                            .id(day)
                        }
                    }
                    .padding(.horizontal, 3).padding(.vertical, 7)
                    // One to three tiles don't fill the row, so they sit in the middle.
                    .frame(minWidth: plan.days.count <= 3 ? geometry.size.width : 0, alignment: .center)
                }
                .scrollIndicators(.hidden)
                .onAppear { scrollProxy.scrollTo(selectedDay, anchor: .center) }
                .onChange(of: selectedDate) { _, date in
                    withAnimation(motion) { scrollProxy.scrollTo(plan.day(for: date), anchor: .center) }
                }
            }
        }
        .frame(height: DayTile.rowHeight)
    }

    private func note(_ text: String) -> some View {
        Label(text, systemImage: "sparkles")
            .scaledFont(13, maxScale: 1.25)
            .foregroundStyle(Theme.ink.opacity(0.8))
            .fixedSize(horizontal: false, vertical: true)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface.opacity(0.7), in: .rect(cornerRadius: 16))
            .accessibilityLabel("Why this plan: \(text)")
    }

    /// Sits on the card's top edge.
    private var mascot: some View {
        HomeMascotIllustration()
            .frame(width: 128)
            .alignmentGuide(.top) { $0.height * HomeMascotIllustration.cardEdge }
            .offset(x: -6)
            .accessibilityHidden(true).allowsHitTesting(false)
    }
}
