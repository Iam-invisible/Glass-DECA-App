//
//  ActivityCard.swift
//  LCVI DECA Study App
//
//  The last four weeks as bars on the blue at the top of You. Sliding across
//  the bars reads out a day.
//

import SwiftUI

struct ActivityBars: View {
    /// Oldest first, ending today.
    let days: [DailyProgressSnapshot]

    /// The bar being read. Nil is today, the last one.
    @State private var picked: Int?
    /// True while a finger is on the bars. It clears itself when the page
    /// takes the finger for a scroll.
    @GestureState private var isReading = false
    @Environment(\.glassReduceMotion) private var reduceMotion

    private var index: Int { min(max(0, picked ?? days.count - 1), max(0, days.count - 1)) }
    private var peak: Int { max(1, days.map(\.answered).max() ?? 1) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            bars
                .frame(height: 92)

            Text(readout)
                .font(.appFootnote.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)
                .accessibilityHidden(true)
        }
        .onChange(of: days) { _ in picked = nil }
    }

    private var bars: some View {
        GeometryReader { geo in
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(Array(days.enumerated()), id: \.offset) { i, day in
                    ActivityBar(height: height(of: day, in: geo.size.height),
                                width: width(i), isPicked: i == index,
                                delay: Double(i) * 0.014)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                }
            }
            .animation(reduceMotion ? nil : Motion.snappy, value: index)
            .animation(reduceMotion ? nil : Motion.snappy, value: isReading)
            .contentShape(Rectangle())
            // Beside the scroll view's own drag rather than instead of it, and
            // only for a sideways slide, so the page still scrolls from here.
            .simultaneousGesture(
                DragGesture(minimumDistance: 8)
                    .updating($isReading) { drag, reading, _ in
                        if abs(drag.translation.width) > abs(drag.translation.height) { reading = true }
                    }
                    .onChanged { drag in
                        guard abs(drag.translation.width) > abs(drag.translation.height) else { return }
                        pick(at: drag.location.x, width: geo.size.width)
                    }
            )
            .simultaneousGesture(
                SpatialTapGesture().onEnded { pick(at: $0.location.x, width: geo.size.width) }
            )
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Questions a day, last \(days.count) days")
        .accessibilityValue(readout)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: picked = min(days.count - 1, index + 1)
            case .decrement: picked = max(0, index - 1)
            @unknown default: break
            }
        }
    }

    /// Under the finger the bars open out around the one being read.
    private func width(_ i: Int) -> CGFloat {
        guard isReading, !reduceMotion else { return 5 }
        switch abs(i - index) {
        case 0:  return 9
        case 1:  return 7
        default: return 5
        }
    }

    /// A day with nothing keeps a dot, so the four weeks read as four weeks.
    private func height(of day: DailyProgressSnapshot, in full: CGFloat) -> CGFloat {
        day.answered == 0 ? 5 : max(10, full * CGFloat(day.answered) / CGFloat(peak))
    }

    private func pick(at x: CGFloat, width: CGFloat) {
        guard width > 0, !days.isEmpty else { return }
        let new = min(days.count - 1, max(0, Int(x / width * CGFloat(days.count))))
        guard new != index else { return }
        picked = new
        Haptics.select()
    }

    private var readout: String {
        guard days.indices.contains(index) else { return "0 today" }
        let count = days[index].answered.formatted()
        if index == days.count - 1 { return "\(count) today" }
        guard let date = DayKey.date(from: days[index].dayKey) else { return count }
        return "\(count) on \(date.formatted(.dateTime.weekday(.wide).day().month(.wide)))"
    }
}

/// One day. It grows from a dot, a moment after the day before it.
private struct ActivityBar: View {
    let height: CGFloat
    let width: CGFloat
    let isPicked: Bool
    let delay: Double
    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var grown = false

    var body: some View {
        Capsule()
            .fill(.white.opacity(isPicked ? 1 : 0.42))
            .frame(width: width, height: grown || reduceMotion ? height : 5)
            .onceLaidOut { withAnimation(Motion.gentle.delay(0.15 + delay)) { grown = true } }
    }
}
