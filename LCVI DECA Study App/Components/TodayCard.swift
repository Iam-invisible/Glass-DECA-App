//
//  TodayCard.swift
//  LCVI DECA Study App
//
//  The cobalt card at the top of Study: today's questions on an arc of ticks,
//  and the one button that starts practice. The rest of the screen is a plain
//  list, so this is the only thing on it that asks for attention.
//

import SwiftUI

/// Today's two goals as one position on the arc and one line of words. Kept
/// apart from the view so Study's title and the card cannot disagree.
struct TodayState: Equatable {
    let answered: Int
    let goal: Int
    let quickThinkDone: Int
    let quickThinkGoal: Int
    /// False for events that never score a roleplay, which have no such goal.
    let countsQuickThink: Bool

    var questionsMet: Bool { answered >= goal }
    var quickThinksLeft: Int {
        countsQuickThink ? max(0, max(1, quickThinkGoal) - quickThinkDone) : 0
    }
    var allMet: Bool { questionsMet && quickThinksLeft == 0 }

    /// Questions only, so the arc always agrees with the figure under it.
    /// `DailyProgressHero` gave Quick Think a fifth of the sweep, which drew
    /// 7/10 at 56%. The caption and the title carry what is left instead.
    var fraction: Double {
        goal <= 0 ? 1 : min(1, Double(answered) / Double(goal))
    }

    var title: String {
        if allMet { return "Done today" }
        if fraction >= 0.7 { return "Nearly there" }
        if answered == 0 && quickThinkDone == 0 { return "Start today" }
        return "Keep going"
    }

    /// Names what is left once the questions are done, because a full arc
    /// alone would say the day is finished.
    var caption: String {
        guard questionsMet, quickThinksLeft > 0 else { return "questions today" }
        return "\(quickThinksLeft) Quick Think\(quickThinksLeft == 1 ? "" : "s") left"
    }
}

struct TodayCard: View {
    let today: TodayState
    let action: () -> Void

    @EnvironmentObject private var store: AppStore
    @Environment(\.glassReduceMotion) private var reduceMotion

    /// What the card is showing while it is not showing the truth.
    private struct Shown: Equatable {
        var fraction: Double
        var answered: Int
    }

    /// Holds the card where it was while a session covers it, so the ticks
    /// light once the student is looking. Nil follows `today`.
    @State private var held: Shown?
    @State private var covered = false
    /// Stops an earlier run's delayed steps from touching a newer one.
    @State private var runID = 0

    private var truth: Shown { Shown(fraction: today.fraction, answered: today.answered) }

    var body: some View {
        VStack(spacing: 26) {
            AXGate { isAX in
                VStack(spacing: 12) {
                    dial(showsCaption: !isAX)
                    // At the accessibility sizes the caption would push the
                    // figure into the arc, so it goes underneath instead.
                    if isAX { caption }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)

            practiseButton
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
            .fill(Palette.heroGradient))
        .onChange(of: store.fullScreenLayers) { layers in
            if layers > 0 {
                guard !covered else { return }
                covered = true
                runID &+= 1
                held = truth
            } else if covered {
                covered = false
                lightNewTicks()
            }
        }
    }

    // MARK: The dial

    private func dial(showsCaption: Bool) -> some View {
        let shown = held ?? truth
        return TickArc(progress: shown.fraction)
            .aspectRatio(2, contentMode: .fit)
            .frame(maxWidth: 330)
            .overlay(alignment: .bottom) {
                // The figure's line box carries its own space under the digits.
                VStack(spacing: -4) {
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        CountingNumber(value: Double(shown.answered),
                                       font: figureFont,
                                       color: .white)
                        Text(verbatim: "/\(today.goal)")
                            .font(figureFont)
                            .foregroundStyle(Palette.heroQuiet)
                    }
                    .tracking(-2.5)
                    .lineLimit(1)
                    .fixedSize()
                    if showsCaption { caption }
                }
            }
    }

    private var caption: some View {
        Text(today.caption)
            .font(.appCallout)
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
    }

    /// Stepped by length so the widest figure clears the ticks on an iPhone 8,
    /// where the arc is 303pt across. Measured in Manrope Medium: 7/10 clears
    /// by 10pt at 76, 25/30 by 13 at 60 and 999/100 by 11 at 48.
    private var figureFont: Font {
        let length = "\(today.answered)/\(today.goal)".count
        return .numeric(length <= 4 ? 76 : length == 5 ? 60 : 48, weight: .medium)
    }

    private var spoken: String {
        var text = "\(today.answered) of \(today.goal) questions today."
        if today.quickThinksLeft > 0 {
            text += " \(today.quickThinksLeft) Quick Think\(today.quickThinksLeft == 1 ? "" : "s") left."
        }
        return text
    }

    // MARK: The button

    /// White on cobalt in both schemes, so it does not use `PrimaryButton`,
    /// whose colours turn over with the page.
    private var practiseButton: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Text(today.questionsMet ? "Practise more" : "Practise")
                .font(.appBodyMedium)
                .foregroundStyle(Palette.heroInk)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 58)
                .background(RoundedRectangle(cornerRadius: 29, style: .continuous).fill(.white))
        }
        .buttonStyle(PressableButtonStyle(haptic: false))
    }

    // MARK: After a session

    /// Lights the ticks a session earned, one after another, with the figure
    /// counting up beside them. Every path ends with `held` back at nil.
    private func lightNewTicks() {
        let target = truth
        guard !reduceMotion, let start = held, target != start else {
            held = nil
            return
        }
        runID &+= 1
        let run = runID
        // A beat for the cover to finish leaving.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            guard run == runID else { return }
            withAnimation(.easeOut(duration: 0.9)) { held = target }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            guard run == runID else { return }
            held = nil
        }
    }
}

// MARK: - The arc

/// A half circle of ticks that light from the left, with a dot at the front.
/// `Animatable`, or the ticks would jump to the end value (§8.10).
struct TickArc: View, Animatable {
    /// 0...1.
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    private static let count = 61
    private static let tickLength: CGFloat = 26
    private static let dotRadius: CGFloat = 7

    var body: some View {
        Canvas { context, size in
            let p = min(1, max(0, progress))
            // Inside the frame by the dot, so nothing is clipped at the ends.
            let centre = CGPoint(x: size.width / 2, y: size.height - Self.dotRadius)
            let outer = min(size.width / 2, size.height) - Self.dotRadius
            let style = StrokeStyle(lineWidth: 2.6, lineCap: .round)

            func point(_ fraction: Double, _ radius: CGFloat) -> CGPoint {
                let angle = Double.pi * (1 + fraction)
                return CGPoint(x: centre.x + radius * CGFloat(cos(angle)),
                               y: centre.y + radius * CGFloat(sin(angle)))
            }

            for i in 0..<Self.count {
                let at = Double(i) / Double(Self.count - 1)
                var tick = Path()
                tick.move(to: point(at, outer - Self.tickLength))
                tick.addLine(to: point(at, outer))
                let lit = p > 0 && at <= p + 0.0001
                context.stroke(tick, with: .color(.white.opacity(lit ? 1 : 0.34)), style: style)
            }

            guard p > 0 else { return }
            let head = point(p, outer)
            context.fill(Path(ellipseIn: CGRect(x: head.x - Self.dotRadius,
                                                y: head.y - Self.dotRadius,
                                                width: Self.dotRadius * 2,
                                                height: Self.dotRadius * 2)),
                         with: .color(.white))
        }
    }
}
