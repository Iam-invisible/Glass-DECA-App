//
//  ActivityCard.swift
//  LCVI DECA Study App
//
//  The cobalt card at the top of Progress: every question answered so far, and
//  the last four weeks as bars. Sliding across the bars reads out a day.
//

import SwiftUI

struct ActivityCard: View {
    let total: Int
    /// Oldest first, ending today.
    let days: [DailyProgressSnapshot]

    /// The bar being read. Nil is today, the last one.
    @State private var picked: Int?

    private var index: Int { min(max(0, picked ?? days.count - 1), max(0, days.count - 1)) }
    private var peak: Int { max(1, days.map(\.answered).max() ?? 1) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(total.formatted())
                .font(.numeric(64, weight: .medium))
                .tracking(-2.5)
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(total == 1 ? "question answered" : "questions answered")
                .font(.appCallout)
                .foregroundStyle(.white)

            bars
                .frame(height: 96)
                .padding(.top, 26)

            Text(readout)
                .font(.appCallout)
                .monospacedDigit()
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 14)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(24)
        .background(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
            .fill(Palette.heroGradient))
        .onChange(of: days) { _ in picked = nil }
    }

    private var bars: some View {
        GeometryReader { geo in
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(Array(days.enumerated()), id: \.offset) { i, day in
                    Capsule()
                        .fill(.white.opacity(i == index ? 1 : 0.42))
                        .frame(width: 5, height: height(of: day, in: geo.size.height))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                }
            }
            .contentShape(Rectangle())
            // Beside the scroll view's own drag rather than instead of it, and
            // only for a sideways slide, so the page still scrolls from here.
            .simultaneousGesture(
                DragGesture(minimumDistance: 8)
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

    /// A day with nothing keeps a dot, so the four weeks read as four weeks.
    private func height(of day: DailyProgressSnapshot, in full: CGFloat) -> CGFloat {
        day.answered == 0 ? 5 : max(10, full * CGFloat(day.answered) / CGFloat(peak))
    }

    private func pick(at x: CGFloat, width: CGFloat) {
        guard width > 0, !days.isEmpty else { return }
        let new = min(days.count - 1, max(0, Int(x / width * CGFloat(days.count))))
        guard new != index else { return }
        picked = new
        Haptics.tap()
    }

    private var readout: String {
        guard days.indices.contains(index) else { return "0 today" }
        let count = days[index].answered.formatted()
        if index == days.count - 1 { return "\(count) today" }
        guard let date = DayKey.date(from: days[index].dayKey) else { return count }
        return "\(count) on \(date.formatted(.dateTime.weekday(.wide).day().month(.wide)))"
    }
}
