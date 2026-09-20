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

    @EnvironmentObject private var store: AppStore

    @Environment(\.glassReduceMotion) private var reduceMotion

    /// What the arc is drawing, when that is deliberately not the truth yet.
    /// `nil` means "follow `fraction`", which is also the release: anything that
    /// goes wrong leaves the dial simply correct.
    @State private var held: Double? = nil
    /// The fraction as it was when the session opened.
    @State private var baseline: Double? = nil
    @State private var reform: DayArc.Reform? = nil
    /// Which run the pending beats belong to.
    ///
    /// A session finished and immediately followed by another would leave the
    /// first run's timers alive: its last beat sets `held = nil` on a 1.46s
    /// fuse, and the second run has set `held` by then — so the dial would jump
    /// to the truth in the middle of holding. Same family as §8.3, a view
    /// outliving the event that configured it. Every beat checks it still owns
    /// the run before touching anything.
    @State private var runID = 0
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

    // MARK: - The reform

    /// Four beats: erupt, travel, settle, release.
    ///
    /// Timed with `asyncAfter` rather than keyframes, because `keyframeAnimator`
    /// and `PhaseAnimator` are both iOS 17 and this target is 16.4 — the intro's
    /// choreography is baked the same way (§5).
    ///
    /// **Every exit releases `held`.** §6a's rule for the coin flight is that a
    /// balance held back and never drained is a wallet that lies; the same
    /// applies harder here, because a dial stuck at yesterday's figure is wrong
    /// rather than merely late.
    private func playReform() {
        guard let start = baseline else { return }
        baseline = nil

        let target = fraction
        // Nothing earned, or a student who has asked for less motion. Either
        // way the dial goes straight to the truth.
        guard !reduceMotion, target > start + 0.004 else {
            held = nil
            return
        }

        // Fixed for the run — see `Reform.count`. Scaled by the distance
        // travelled so a two-question session does not throw forty pixels, and
        // capped so a zero-to-done day does not either.
        let span = target - start
        let count = min(34, max(9, Int(span * 64)))
        // The tip that crumbles. Small, so the pull-back reads as the end
        // breaking up rather than as the dial losing ground.
        let eps = min(0.045, start)

        runID &+= 1
        let run = runID

        held = start
        reform = DayArc.Reform(from: start - eps, to: start,
                               scatter: 0, opacity: 0, count: count)

        // 1. The end pixelates and the pixels push off the band.
        //
        // **On the next turn, not this one.** Creating the particles and
        // animating them in the same update coalesces into a single change:
        // SwiftUI inserts the views already carrying the final offset, so they
        // appear fully scattered instead of bursting out of the end. One turn
        // of the run loop buys a frame at the initial state to animate *from*,
        // and it costs nothing to look at because that frame is at opacity 0.
        DispatchQueue.main.async {
            guard run == runID else { return }
            withAnimation(.easeOut(duration: 0.30)) {
                reform?.scatter = 1
                reform?.opacity = 1
                held = start - eps
            }
        }

        // 2. They spread along what was earned. `to` is the only thing moving,
        //    so each pixel walks its own share of the new distance.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) {
            guard run == runID else { return }
            withAnimation(.easeInOut(duration: 0.62)) {
                reform?.to = target
                reform?.scatter = 0.72
            }
        }

        // 3. They drop back onto the centreline and fade as the solid arrives
        //    underneath them.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.96) {
            guard run == runID else { return }
            withAnimation(.easeOut(duration: 0.44)) {
                reform?.scatter = 0
                reform?.opacity = 0
                held = target
            }
        }

        // 4. Hand the dial back to the truth.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.46) {
            guard run == runID else { return }
            reform = nil
            held = nil
        }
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
        // **The cover opening and closing is the whole trigger**, and it is read
        // here rather than plumbed from the runner. Every full-screen flow
        // maintains `fullScreenLayers` already (§4), so watching it catches a
        // practice session, a mock exam and a Quick Think without any of them
        // knowing this exists — and this view stays alive *behind* the cover, so
        // it can remember what the day looked like before.
        .onChange(of: store.fullScreenLayers) { layers in
            if layers > 0 {
                if baseline == nil {
                    baseline = fraction
                    // Hold the dial where it was. The answers land while the
                    // cover is up, so without this the arc has already swept to
                    // its new value by the time anyone can see it.
                    held = fraction
                }
            } else {
                playReform()
            }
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
                .axLineLimit(1)
                .axScale(0.7)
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
    /// How far the figure's ink sits below the inner edge of the stroke.
    ///
    /// **A stated constant rather than whatever two line boxes leave over**,
    /// which is the whole fix below.
    private static let wellClearance: CGFloat = 22

    private var dial: some View {
        // **Top-aligned, and that is the fix rather than a bigger number.**
        //
        // Bottom-aligned, the figure's position was whatever the caption left
        // it — and `appDisplay` is `fixedSize` while `.appCallout` is not, so
        // every step of Dynamic Type grew the caption and **pushed the figure
        // up into the arc**. Computed from the real metrics: 15.7pt of clearance
        // at default type, 8.2 at 134%, and **1.1pt on the phone this was
        // reported from**, which is a caption box of about 36pt — around 166%.
        // The digits were touching the stroke.
        //
        // Pinned to the top, the figure sits at a fixed offset from the arc's
        // own frame and the caption grows *downward* instead. Clearance is then
        // `wellClearance - 0.9` at every text size rather than degrading
        // through the range, and the block simply gets taller when the caption
        // does, which is what a growing caption should cost.
        //
        // The comment that used to sit here claimed 20.3 and 12.9. The
        // arithmetic gives 15.7 and 8.2, so those figures were wrong as well as
        // fragile; they are corrected here rather than carried forward.
        ZStack(alignment: .top) {
            // 256 rather than 232, and the line width deliberately stays at
            // 17. Measured on the digits' ink rather than their line box — a
            // 62pt Instrument Serif line box is 80.6pt and the "3" is 45.8 of
            // it, so the box overstates the collision every time. The wider arc
            // is what buys the well its depth: the inner edge sits 17pt below
            // the frame's top at 256, against 24 at 232. It costs 12pt of
            // height and still leaves 39.5pt either side on a 375pt phone.
            DayArc(progress: held ?? fraction, tint: tint,
                   diameter: 256, lineWidth: 17, reform: reform)

            // 5 rather than 1. At 62pt against 16pt, one point is not a
            // relationship — the two read as one lump.
            VStack(spacing: 5) {
                CountingNumber(value: Double(answered),
                               font: .appDisplay(62),
                               color: Palette.textPrimary)
                    .scaleEffect(bump)
                Text("of \(goal) today")
                    .font(.appCallout)
                    .foregroundStyle(Palette.textSecondary)
            }
            // The offset that sets the clearance. `wellClearance` is measured
            // to the *ink*: the digit's ink starts 16.1pt below its own box top
            // — 0.990 em of ascender less 0.730 of glyph, at 62pt — against an
            // inner edge 17pt down, so the two nearly cancel and the padding is
            // the clearance plus the 0.9 between them.
            .padding(.top, Self.wellClearance + 0.9)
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
                .axScale(0.7)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
