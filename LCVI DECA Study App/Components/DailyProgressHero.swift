//
//  DailyProgressHero.swift
//  LCVI DECA Study App
//
//  The day, stated once and stated large.
//
//  Study was saying the same thing three times: a `GoalLine` near the top
//  ("1 / 10 today"), a Streak feature card, and a `TrackStatCard` at the bottom
//  reading "Questions today · 1 of 10" over a bar. Three renderings of one
//  number, none of them big enough to be the answer to "how am I doing".
//
//  **The arc is back.** It was cut when this screen was rebuilt around a
//  browse-grid reference, and the note left behind said it was "a real object
//  and genuinely missed" — the thing it bought was a grid starting above the
//  fold. That trade is off: a study app's home screen should open on the day,
//  and the grid is one scroll away rather than gone.
//
//  **What this deliberately does not carry is the streak.** The streak is a
//  different timescale — a run of days, not today — and it has its own feature
//  card. Putting it here too would reintroduce exactly the duplication this
//  replaced. The three figures under the arc are all today's.
//

import SwiftUI

struct DailyProgressHero: View {
    let date: Date
    let answered: Int
    let goal: Int
    let correct: Int
    /// Quick Think is the second daily goal, and only for events whose
    /// competition actually scores a roleplay — the catalogue decides, so a
    /// student who will never present is not shown a dial they cannot use.
    let quickThinkDone: Int
    let quickThinkGoal: Int
    let showsQuickThink: Bool
    let actionTitle: String
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The figure's landing bump. `Motion.bubble` is legal here by the area
    /// rule — this is one glyph, not a panel.
    @State private var bump: CGFloat = 1

    private var questionsMet: Bool { answered >= goal }
    private var allMet: Bool {
        questionsMet && (!showsQuickThink || quickThinkDone >= max(1, quickThinkGoal))
    }

    /// The arc's own colour says which goal is still counting. Gold was the
    /// original here; on a five-colour palette that role is `emphasis`.
    private var tint: Color {
        if allMet { return Palette.success }
        if questionsMet { return Palette.accent }
        return Palette.emphasis
    }

    /// Both goals feed one sweep, so the arc is *the day* rather than a stacked
    /// chart of two jobs. The figures beneath it are where the split is stated.
    private var fraction: Double {
        let questions = goal <= 0 ? 1 : min(1, Double(answered) / Double(goal))
        guard showsQuickThink else { return questions }
        let think = min(1, Double(quickThinkDone) / Double(max(1, quickThinkGoal)))
        // Weighted, not averaged: ten questions is most of a day's work and one
        // Quick Think is not half of it. An even split made a single Quick
        // Think fill the arc to the midpoint on a day with nothing else done.
        return questions * 0.8 + think * 0.2
    }

    private var status: String {
        if allMet { return "Done today" }
        if questionsMet { return "Nearly there" }
        if answered == 0 && quickThinkDone == 0 { return "Start today" }
        return "Keep going"
    }

    var body: some View {
        VStack(spacing: 18) {
            header
            dial
            figures
            PrimaryButton(title: actionTitle, action: action)
        }
        // Floats. The screen's rule is that cards group lists and single
        // figures float, and this is one figure — Progress's day block and
        // the week chart already sit off their cards. The rim goes with the
        // card rather than being kept: it draws a lit top edge and a dark
        // foot onto a surface, and with no surface there is no edge to light.
        .frame(maxWidth: .infinity)
        // The card was carrying 20pt of padding, and that is what held this
        // block off its neighbours — losing it cut the gap from 42pt to the
        // stack's bare 22, which wedges a tall block between a strip and a
        // card. 10 here puts it at 32, which is `sectionSpacing`: this is the
        // one floating thing in a run of carded ones, so it reads as its own
        // group and takes a group's gap. Vertical only — floating content
        // sits at the gutter, the way Progress's day block already does.
        .padding(.vertical, 10)
        .onChange(of: answered) { _ in
            guard !reduceMotion else { return }
            withAnimation(Motion.bubble) { bump = 1.1 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                withAnimation(Motion.bubble) { bump = 1 }
            }
        }
        .accessibilityElement(children: .contain)
    }

    // MARK: Header

    private var header: some View {
        VStack(spacing: 3) {
            Text(Self.dateLine.string(from: date).uppercased())
                .font(.appCaptionBold)
                .tracking(1.1)
                .foregroundStyle(Palette.textTertiary)
            Text(status)
                .font(.appTitle)
                .foregroundStyle(Palette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }

    private static let dateLine: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEEE, MMMM d"
        return f
    }()

    // MARK: The dial

    /// The figure sits in the well the semicircle leaves, which is what makes
    /// the shape and the number read as one object rather than as a chart with
    /// a caption under it.
    ///
    /// `.bottom` alignment rather than `.center`: `DayArc` crops itself to half
    /// its diameter, so its centre is the *baseline* of the arc and a centred
    /// figure would sit on the stroke.
    private var dial: some View {
        ZStack(alignment: .bottom) {
            // 256 rather than 232, and the line width deliberately stays at
            // 17. Measured on the digits' ink rather than their line box — a
            // 62pt Instrument Serif line box is 80.6pt but the figures are
            // only 44.6pt of it, so the box overstates the collision. At 232
            // the ink cleared the inner edge of the stroke by 8.3pt at default
            // type and **0.9pt at 134%**, which is touching; 256 gives 20.3
            // and 12.9. It costs 12pt of height and still leaves 39.5pt either
            // side of the arc on a 375pt phone.
            DayArc(progress: fraction, tint: tint, diameter: 256, lineWidth: 17)

            // 5 rather than 1. At 62pt against 16pt, one point is not a
            // relationship — the two read as one lump. The room to open it is
            // what the wider arc bought: this still clears by 16.3pt at
            // default type and 8.9pt at 134%.
            VStack(spacing: 5) {
                CountingNumber(value: Double(answered),
                               font: .appDisplay(62),
                               color: Palette.textPrimary)
                    .scaleEffect(bump)
                Text("of \(goal) today")
                    .font(.appCallout)
                    .foregroundStyle(Palette.textSecondary)
            }
            .padding(.bottom, 4)
        }
        .frame(maxWidth: .infinity)
        // `DayArc` crops to its radius rather than clipping, so the round caps
        // paint about half a line width *below* the frame it reports. Without
        // this the stack's 18pt gap is really 9 and the figures row sits under
        // the caps.
        .padding(.bottom, 10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(answered) of \(goal) questions today. \(status).")
    }

    // MARK: Figures

    private var figures: some View {
        HStack(spacing: 0) {
            figure(label: "Correct", value: "\(correct)")
            divider
            figure(label: "Accuracy",
                   value: answered == 0 ? "—" : "\(Int((Double(correct) / Double(answered) * 100).rounded()))%")
            if showsQuickThink {
                divider
                figure(label: "Quick Think", value: "\(quickThinkDone)/\(max(1, quickThinkGoal))")
            }
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(Palette.stroke)
            .frame(width: 1, height: 32)
    }

    private func figure(label: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(label)
                .font(.appFootnote)
                .foregroundStyle(Palette.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(value)
                .font(.numeric(20, weight: .bold))
                .foregroundStyle(Palette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
