import SwiftUI

/// The bar chart on Progress: planned and credited time for each day of the week or month. Bars can be tapped.
struct LearningChart: View {
    let timeline: ProgressTimeline
    let range: ProgressRange
    let height: CGFloat
    let selectedBucketID: String?
    let onSelect: (ProgressChartBucket) -> Void

    private let creditedColor = Color(hex: 0xA99BC9)

    /// The top of the chart: the longest day, rounded up to whole hours.
    private var maximumMinutes: Int {
        let longestDay = timeline.buckets.map { max($0.plannedMinutes, $0.loggedMinutes) }.max() ?? 0
        return max(60, Int(ceil(Double(longestDay) / 60)) * 60)
    }

    var body: some View {
        let maximum = maximumMinutes
        VStack(spacing: 12) {
            heading
            HStack(alignment: .top, spacing: 10) {
                hourLabels(upTo: maximum)
                HStack(alignment: .top, spacing: range == .month ? 2 : 3) {
                    ForEach(Array(timeline.buckets.enumerated()), id: \.element.id) { index, bucket in
                        column(for: bucket, index: index, maximum: maximum)
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(range.rawValue) learning time chart")
    }

    // MARK: - Heading and scale

    private var heading: some View {
        HStack(spacing: 8) {
            Text("A LITTLE LEARNING, EVERY DAY")
                .scaledFont(9, weight: .semibold, maxScale: 1.15).tracking(1.2)
                .lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            legend("Credited", color: creditedColor)
            legend("Planned", color: Theme.surface.opacity(0.65))
        }
        .foregroundStyle(Theme.deepPurple)
    }

    private func legend(_ title: String, color: Color) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(title).scaledFont(9, maxScale: 1.2)
        }
    }

    /// Five labels from the top of the chart down to 0, such as "2h" and "0.5h".
    private func hourLabels(upTo maximum: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach((0...4).reversed(), id: \.self) { step in
                let hours = Double(maximum) * Double(step) / 4 / 60
                Text(step == 0 ? "0" : hours.formatted(.number.precision(.fractionLength(0...1))) + "h")
                    .scaledFont(9, maxScale: 1.2)
                    .foregroundStyle(Theme.deepPurple.opacity(0.8))
                    .frame(height: step == 0 ? 12 : height / 4, alignment: .topLeading)
            }
        }
        .frame(width: 25)
    }

    // MARK: - Bars

    private func column(for bucket: ProgressChartBucket, index: Int, maximum: Int) -> some View {
        let isSelected = bucket.id == selectedBucketID
        // A month has room for a label under every fifth day and the last one.
        let hasLabel = range == .week || index.isMultiple(of: 5) || index == timeline.buckets.count - 1
        return Button { onSelect(bucket) } label: {
            VStack(spacing: 10) {
                bar(for: bucket, isSelected: isSelected, maximum: maximum)
                    .frame(maxWidth: range == .month ? 8 : 31)
                    .frame(maxWidth: .infinity)
                    .frame(height: height, alignment: .bottom)
                Text(hasLabel ? bucket.label : "")
                    .scaledFont(range == .month ? 8 : 11, weight: isSelected ? .bold : .regular, maxScale: 1.2)
                    .foregroundStyle(isSelected ? Theme.ink : Theme.deepPurple.opacity(0.7))
                    .fixedSize(horizontal: true, vertical: false)
                    .frame(maxWidth: .infinity).frame(height: 29)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(bucket.title), \(LearningProgress.duration(bucket.loggedMinutes)) credited, \(LearningProgress.duration(bucket.plannedMinutes)) planned")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("progress.bar.\(index)")
    }

    /// The credited time in front of the planned time. A day with neither gets a thin line.
    @ViewBuilder
    private func bar(for bucket: ProgressChartBucket, isSelected: Bool, maximum: Int) -> some View {
        let plannedHeight = height * CGFloat(bucket.plannedMinutes) / CGFloat(maximum)
        let creditedHeight = height * CGFloat(bucket.loggedMinutes) / CGFloat(maximum)
        let hasTick = range == .week && bucket.isComplete && creditedHeight >= plannedHeight && creditedHeight >= 24
        if bucket.plannedMinutes > 0 || bucket.loggedMinutes > 0 {
            ZStack(alignment: .bottom) {
                Capsule().fill(Theme.surface.opacity(isSelected ? 0.72 : 0.42))
                    .frame(height: bucket.plannedMinutes > 0 ? max(1, plannedHeight) : 0)
                if bucket.loggedMinutes > 0 {
                    Rectangle()
                        .fill(isSelected ? Theme.deepPurple : creditedColor)
                        .frame(height: max(1, creditedHeight))
                        .overlay(alignment: .top) {
                            if hasTick {
                                Image(systemName: "checkmark")
                                    .scaledFont(12, weight: .bold)
                                    .foregroundStyle(Theme.background)
                                    .padding(.top, 10)
                            }
                        }
                }
            }
            .frame(height: max(1, plannedHeight, creditedHeight))
            .clipShape(Capsule())
        } else {
            Capsule().fill(Theme.deepPurple.opacity(isSelected ? 0.7 : 0.2)).frame(height: 3)
        }
    }
}
