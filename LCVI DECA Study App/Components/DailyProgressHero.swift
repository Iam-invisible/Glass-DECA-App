//
//  DailyProgressHero.swift
//  LCVI DECA Study App
//
//  Home-screen summary of today's questions and Quick Think goal. Streaks are
//  shown separately because they cover multiple days.
//

import SwiftUI

struct DailyProgressHero: View {
    let date: Date
    let answered: Int
    let goal: Int
    let correct: Int
    /// Quick Think appears only for events that include a roleplay.
    let quickThinkDone: Int
    let quickThinkGoal: Int
    let showsQuickThink: Bool
    let actionTitle: String
    let action: () -> Void

    @EnvironmentObject private var store: AppStore

    @Environment(\.glassReduceMotion) private var reduceMotion

    /// Temporarily holds the arc at its pre-session value during the completion effect.
    @State private var held: Double? = nil
    /// The fraction as it was when the session opened.
    @State private var baseline: Double? = nil
    @State private var reform: DayArc.Reform? = nil
    /// Prevents delayed animation steps from changing a newer run.
    @State private var runID = 0
    /// Scale used for the figure's landing bump.
    @State private var bump: CGFloat = 1

    private var questionsMet: Bool { answered >= goal }
    private var allMet: Bool {
        questionsMet && (!showsQuickThink || quickThinkDone >= max(1, quickThinkGoal))
    }

    /// The arc colour shows which goal is still in progress.
    private var tint: Color {
        if allMet { return Palette.success }
        if questionsMet { return Palette.markAccent }
        return Palette.emphasis
    }

    /// Combines both goals into one daily-progress value.
    private var fraction: Double {
        let questions = goal <= 0 ? 1 : min(1, Double(answered) / Double(goal))
        guard showsQuickThink else { return questions }
        let think = min(1, Double(quickThinkDone) / Double(max(1, quickThinkGoal)))
        // Questions make up most of the daily workload.
        return questions * 0.8 + think * 0.2
    }

    // MARK: - The reform

    /// Runs the four-step completion effect with APIs available on iOS 16.4.
    /// Every exit releases `held` so the dial returns to the current value.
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

        // Fixed for the run; see `Reform.count`. Scaled by the distance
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

        // Insert particles first, then animate on the next run-loop turn so
        // SwiftUI captures their initial state.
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
        VStack(spacing: 22) {
            header
            dial
            figures
            // 72, up from 60 on request: taller, not wider. Its corner radius,
            // sheen and metal band all derive from `minHeight`, so they follow.
            PrimaryButton(title: actionTitle,
                          minHeight: 72,
                          metalBorder: true,
                          action: action)
        }
        // Full-screen flow changes trigger the completion effect without adding
        // callbacks to every runner.
        .onChange(of: store.fullScreenLayers) { layers in
            if layers > 0 {
                if baseline == nil {
                    // A cover opened while the last run is still playing out.
                    // Its later beats would release the hold under this cover
                    // and the dial would jump back when it closes, so the
                    // run token moves on and they return early.
                    runID &+= 1
                    reform = nil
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
        // Keep the single figure off a card.
        .frame(maxWidth: .infinity)
        // Restore section spacing around this uncarded block.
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
                // Secondary rather than tertiary: tertiary is 2.51:1 on the
                // light canvas, under the 4.5 small text needs.
                .foregroundStyle(Palette.textSecondary)
            Text(status)
                // The ladder's top role rather than an invented size, and it
                // still scales with Dynamic Type. Measured against the face
                // that actually ships: the widest state, "Nearly there", is
                // 245.3pt at 134% on an iPhone 8's 335pt of content, with
                // 89.7pt to spare. §5's warning that 40 was "not a margin" was
                // derived on Area Inktrap, which is a far wider face, and §5
                // says in the same breath that a new display face needs this
                // re-derived rather than inherited.
                .font(.appLargeTitle)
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

    /// Bottom alignment places the figure below `DayArc`'s cropped centreline.
    private var dial: some View {
        ZStack(alignment: .bottom) {
            // 296 leaves 19.5pt either side of a 375pt phone's content, and the
            // band follows it at 19 so the dial does not read as a thinner ring
            // on a bigger circle — 19/296 against the 17/256 it replaces.
            DayArc(progress: held ?? fraction, tint: tint,
                   diameter: 296, lineWidth: 19, reform: reform)

            // Font line height already leaves enough space between the figure
            // and caption; zero stack spacing also improves clearance below the arc.
            VStack(spacing: 0) {
                CountingNumber(value: Double(answered),
                               font: .appDisplay(76),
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
        // this the stack's gap is really half of it and the figures row sits
        // under the caps. Half of 19 is 9.5, so 10 still covers the wider band.
        .padding(.bottom, 10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(answered) of \(goal) questions today. \(status).")
    }

    // MARK: Figures

    /// A row, and a column at the accessibility sizes, where three labels
    /// cannot share an iPhone 8's width: "Quick Think" needs 162pt at AX3
    /// against a 112pt column. Below AX this is the same row as before.
    private var figures: some View {
        AdaptiveStack(horizontalSpacing: 0, verticalSpacing: 12) {
            figure(label: "Correct", value: "\(correct)")
            divider
            figure(label: "Accuracy",
                   value: answered == 0 ? "—" : "\(Int((Double(correct) / Double(answered) * 100).rounded()))%")
            if showsQuickThink {
                divider
                // "of", not a slash, as every other figure in the app reads.
                figure(label: "Quick Think", value: "\(quickThinkDone) of \(max(1, quickThinkGoal))")
            }
        }
    }

    private var divider: some View {
        AXGate { isAX in
            if !isAX {
                Rectangle()
                    .fill(Palette.stroke)
                    .frame(width: 1, height: 40)
            }
        }
    }

    private func figure(label: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(label)
                // The ladder's next role up. The widest label, "Quick Think",
                // measures 113.9pt at 134% against a 111pt column on an
                // iPhone 8, so it shrinks to 0.97 in that one case — well
                // inside the floor below, and imperceptible.
                .font(.appCallout)
                .foregroundStyle(Palette.textSecondary)
                .axLineLimit(1, accessibility: 2)
                .minimumScaleFactor(0.8)
            Text(value)
                .font(.numeric(26, weight: .bold))
                .foregroundStyle(Palette.textPrimary)
                .lineLimit(1)
                .axScale(0.7)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
