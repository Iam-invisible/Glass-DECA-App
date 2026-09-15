//
//  TodayPanel.swift
//  LCVI DECA Study App
//
//  The day — both goals and the streak — as one object.
//
//  They used to be two separate dials sitting side by side, each with its own
//  ring and its own full-width button. Once the cards came off, that read as
//  two unrelated widgets that happened to be adjacent: two big empty rings
//  competing for the eye and two heavy buttons competing for the thumb, with
//  nothing saying they were the same thought.
//
//  One object fixes the relationship rather than the styling. The day is one
//  arc, and both goals feed it.
//
//  It was a 176pt ring inside a 244pt bloom — 243pt of the roughly 500pt an
//  iPhone 8 shows above the fold, spent on a number the line under the title
//  and both cards already stated. What the ring was actually for was that one
//  object means one day; the bottom half of it was holding nothing. Half a
//  ring keeps the object, and the well it leaves is where the figure goes, so
//  the shape and the number read as one thing.
//
//  The figure answers the question a student actually has, which is "what is
//  left", not "what have I done". Done-versus-goal is already on the cards
//  below, so repeating it here would spend the most prominent line on the
//  screen saying something twice.
//
//  The streak sits inside this panel rather than under it. Left outside it was
//  a bare line in a different visual language directly beneath a composed
//  panel, which read as something that had fallen off. It is the third fact
//  about today, so it belongs in the thing that states today.
//
//  The two goal rows carry the app's card treatment — opaque fill and a soft
//  shadow, the same as everything else. They used to be tinted, with a wash and
//  a gradient border in each goal's colour; that argument was about the surface
//  when it should have been about the contents. The row already carries a
//  tinted glyph, a title and its own figures, and those are what a student
//  reads.
//
//  The streak is the one card here that is not a control and not about today.
//  What separates it is no longer a gold gradient and a bloom — it is that the
//  flame and the count are the only accent-coloured things on the screen, which
//  is the app's answer to the reference's one coloured figure. It keeps the
//  wider radius, the count set as a figure instead of a sentence, and the
//  ten-segment track for the freeze it is working toward. That last one is the
//  reason the card earns its extra height — "3 days to your next freeze" is a
//  sentence you have to read, and seven of ten lit is a fact you can see.
//
//  Which goal owns which colour is not arbitrary: the arc carries whichever
//  goal is still counting down, so Questions is the emphasis row and Quick
//  Think the accent one. Swapping them leaves the big shape and the glyph that
//  keys it in two different colours for as long as the first goal is open.
//

import SwiftUI

struct TodayPanel: View {
    let questionsDone: Int
    let questionsGoal: Int
    let quickThinkDone: Int
    let quickThinkGoal: Int
    /// False for events with no roleplay component — then the arc counts only
    /// questions and there is one card, not a hollowed-out version of the pair.
    let showsQuickThink: Bool
    let streak: Int
    let freezes: Int
    let daysUntilNextFreeze: Int
    /// Non-nil when a streak the student just earned is waiting to be shown.
    /// Study only passes it through once nothing is covering the screen.
    var pendingCelebration: Int? = nil
    var onCelebrated: () -> Void = {}
    let onQuestions: () -> Void
    let onQuickThink: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Drives the collect animation.
    ///
    /// Two values rather than one, because they have to end differently. The
    /// flame and the border swell and settle back, so they animate in both
    /// directions. The ripple only ever travels outwards — running one value
    /// back down to zero would have played it in reverse, contracting and
    /// brightening, so it is torn down instead of animated home.
    @State private var collectPhase: Double = 0
    @State private var ripplePhase: Double = 0
    @State private var showsRipple = false
    @State private var isCollecting = false

    private var questionsMet: Bool { questionsDone >= max(1, questionsGoal) }
    private var quickThinkMet: Bool { quickThinkDone >= max(1, quickThinkGoal) }
    private var allMet: Bool { questionsMet && (!showsQuickThink || quickThinkMet) }

    var body: some View {
        // The day leads and everything else reads as support beneath it. The
        // gap is part of what makes it lead: isolation is most of what the
        // ring's 244pt of bloom was buying, and at a tighter gap the first
        // card crowds the figure closely enough to read as a peer of it
        // rather than as support.
        VStack(spacing: 26) {
            dayBar
            goals
            streakCard
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .contain)
        .onChange(of: pendingCelebration) { new in
            if new != nil { collect() }
        }
        .onAppear {
            // Covers the cold case: the app was killed between earning the
            // streak and coming back to look at it.
            if pendingCelebration != nil { collect() }
        }
    }

    /// Plays the collect animation once, then hands the pending value back so
    /// it cannot fire twice for the same streak.
    private func collect() {
        guard !isCollecting else { return }
        isCollecting = true

        guard !reduceMotion else {
            // Nothing to watch, so nothing to wait for.
            isCollecting = false
            onCelebrated()
            return
        }

        collectPhase = 0
        ripplePhase = 0
        showsRipple = true

        withAnimation(.spring(response: 0.5, dampingFraction: 0.55)) {
            collectPhase = 1
        }
        withAnimation(.easeOut(duration: 0.9)) {
            ripplePhase = 1
        }

        // The ripple is fully transparent by the time it is pulled, so this
        // removes nothing the eye can see.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.95) {
            showsRipple = false
            ripplePhase = 0
        }
        // Clearing the pending value is what ends the animation, so it has to
        // outlast every part of it.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.15) {
            withAnimation(Motion.gentle) { collectPhase = 0 }
            isCollecting = false
            onCelebrated()
        }
    }

    private var goals: some View {
        Group {
            VStack(spacing: 10) {
                // Questions is the neutral one and Quick Think takes the
                // accent, which is the opposite of how it read before. The arc
                // carries whichever goal is still counting down, and the arc
                // works in `emphasis` until the questions goal is met — so
                // Questions has to be the emphasis row, or the big shape and
                // the glyph that is supposed to key it are two different
                // colours the whole time the first goal is open.
                goalRow(title: "Questions",
                        symbol: "list.bullet",
                        tint: Palette.emphasis,
                        done: questionsDone,
                        goal: questionsGoal,
                        met: questionsMet,
                        action: onQuestions)

                if showsQuickThink {
                    goalRow(title: "Quick Think",
                            symbol: "brain.head.profile",
                            tint: Palette.accent,
                            done: quickThinkDone,
                            goal: quickThinkGoal,
                            met: quickThinkMet,
                            action: onQuickThink)
                }
            }
        }
    }

    // MARK: Streak

    /// Its own object, not a third goal row. It is deliberately not a button:
    /// nothing here starts anything, and the wider radius against the two
    /// control-radius rows above is what says so without an affordance that
    /// lies.
    private var streakCard: some View {
        VStack(spacing: 11) {
            HStack(spacing: 12) {
                flame

                VStack(alignment: .leading, spacing: -2) {
                    // A figure rather than a sentence. The number is the whole
                    // point of the card and it was previously set at body
                    // weight in the middle of a line of prose.
                    CountingNumber(value: Double(streak),
                                   font: .numeric(30),
                                   color: streak > 0 ? Palette.accent : Palette.textTertiary)
                    Text("day streak")
                        .font(.appCaption)
                        .foregroundStyle(Palette.textSecondary)
                }

                Spacer(minLength: 8)

                freezeCapsule
            }

            freezeTrack
        }
        .padding(.vertical, 13)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(streakSurface)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(streak) day streak, \(freezes) of \(StreakRules.maxFreezes) freezes")
        .accessibilityValue(streakDetail)
    }

    /// The flame, with a bloom behind it and a ripple that leaves the card on
    /// collect. The bloom is the same recipe as the ring's wash — a blurred
    /// static circle — so it costs one cached pass rather than a live blur.
    ///
    /// This and the streak figure beside it are the only accent-coloured
    /// things on Study. That is the whole differentiation the card gets now
    /// that the gold wash and gold border are gone.
    private var flame: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [Palette.accent.opacity(0.34), .clear],
                                     center: .center, startRadius: 1, endRadius: 30))
                .frame(width: 66, height: 66)
                .blur(radius: 6)
                .opacity(streak > 0 ? 1 : 0.35)
                .scaleEffect(1 + collectPhase * 0.4)

            // The ripple: a ring that expands past the glyph and fades as it
            // goes. Drawn only while collecting, so the home screen is not
            // carrying a permanently animating layer.
            if showsRipple {
                Circle()
                    .strokeBorder(Palette.accent.opacity(0.55 * (1 - ripplePhase)), lineWidth: 2)
                    .frame(width: 40, height: 40)
                    .scaleEffect(1 + ripplePhase * 1.6)
            }

            Circle()
                .fill(Palette.accent.opacity(streak > 0 ? 0.18 : 0.10))
                .frame(width: 40, height: 40)

            Image(systemName: "flame.fill")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(streak > 0 ? Palette.accent : Palette.textTertiary)
                // Overshoots and settles. The spring in `collect()` is what
                // makes this a pop rather than a swell.
                .scaleEffect(1 + collectPhase * 0.35)
                .rotationEffect(.degrees(collectPhase * 8))
        }
        .frame(width: 44, height: 44)
    }

    private var freezeCapsule: some View {
        HStack(spacing: 3) {
            Image(systemName: "snowflake")
                .font(.system(size: 11, weight: .bold))
            Text("\(freezes)/\(StreakRules.maxFreezes)")
                .font(.appCaptionBold)
                .monospacedDigit()
        }
        .foregroundStyle(freezes > 0 ? Palette.emphasis : Palette.textTertiary)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(Capsule().fill(freezes > 0 ? Palette.emphasisSoft : Palette.cardSunken))
    }

    /// Ten segments, one per day between earned freezes. Lit segments are the
    /// days already banked. At the freeze cap there is nothing being worked
    /// toward, so the track states that instead of filling a bar that means
    /// nothing.
    private var freezeTrack: some View {
        VStack(alignment: .leading, spacing: 6) {
            if freezes < StreakRules.maxFreezes {
                HStack(spacing: 3) {
                    ForEach(0..<StreakRules.daysPerFreeze, id: \.self) { day in
                        Capsule()
                            .fill(day < bankedDays ? Palette.emphasis : Palette.cardSunken)
                            .frame(height: 4)
                            // The segment that just landed lifts clear of the
                            // rest, so the animation says which day was won.
                            .scaleEffect(y: day == bankedDays - 1 ? 1 + collectPhase * 1.6 : 1)
                    }
                }
            }

            Text(streakDetail)
                .font(.appCaption)
                .foregroundStyle(Palette.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }

    /// Days banked toward the next freeze. A streak sitting exactly on a
    /// multiple of ten has just earned one and starts the next track empty.
    private var bankedDays: Int {
        guard streak > 0 else { return 0 }
        return streak % StreakRules.daysPerFreeze
    }

    /// Gold, and a wider radius than the rows above. The border brightens
    /// while collecting, which is what makes the whole card — rather than one
    /// glyph inside it — the thing that reacts.
    /// A plain card. What makes it not a third goal card is now the flame and
    /// the count, which are the only accent-coloured things on the screen —
    /// the same move the reference makes with its XP figure.
    ///
    /// The permanent gold wash and gold border are gone. A card that is tinted
    /// all the time cannot also brighten to mean something, and brightening on
    /// collect is the part that was worth keeping: the stroke below is fully
    /// transparent at rest and only exists during the collect animation.
    private var streakSurface: some View {
        ZStack {
            RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                .fill(Palette.card)
                .shadow(color: Palette.shadow.opacity(0.06), radius: 18, x: 0, y: 8)

            RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                .strokeBorder(Palette.accent.opacity(collectPhase * 0.7), lineWidth: 2)
        }
    }

    private var streakDetail: String {
        if streak == 0 { return "Answer today to start one" }
        if freezes >= StreakRules.maxFreezes { return "Freezes full" }
        return daysUntilNextFreeze == 1
            ? "1 day to your next freeze"
            : "\(daysUntilNextFreeze) days to your next freeze"
    }

    // MARK: The day

    /// The day as one smooth half ring with the figure seated in its well.
    ///
    /// This was a 176pt ring inside a 244pt bloom — about 243pt of the screen,
    /// which is most of what an iPhone 8 shows above the fold, spent on a
    /// number that the line under the title and the two cards beneath were
    /// already stating. The ring's argument was never its size: it was that
    /// one object means one day. The arc keeps that for 145pt, and the figure
    /// stays large and stays the hero. What went is the empty middle it used
    /// to sit in and the bottom half that was holding nothing.
    private var dayBar: some View {
        ZStack(alignment: .bottom) {
            // There used to be a 270pt bloom behind this — a radial wash of
            // `heroTint` at 20%, blurred, to say "this is the important part
            // without drawing a box". It was written for a coloured tint. With
            // a monochrome one it is 20% black smeared across the top of the
            // screen, which on device reads as a smudge on the glass rather
            // than as light. The arc and a 60pt figure already carry the
            // emphasis; the reference has no glows at all.
            DayArc(progress: dayProgress, tint: heroTint)
            // Seated in the arc's well, so the shape and the number read as one
            // object. At 290pt across the inner edge sits 129pt from centre,
            // and the widest figure the app can produce — three digits from a
            // 100-question goal — is 102pt where 193pt is clear, so it never
            // comes near the stroke.
            headline
                .padding(.bottom, 6)
        }
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }

    /// Whichever goal the figure is currently counting down.
    ///
    /// **The working state is the text colour, not the accent.** The arc is the
    /// largest object on the app's busiest screen, and painting it the accent
    /// made a monochrome design read as a blue one — two-fifths of everything
    /// above the fold in the single colour the palette is supposed to spend
    /// sparingly. It is also the wrong register for it: the figure in the well
    /// is the screen's title as much as it is a number, and titles are set in
    /// the text colour.
    ///
    /// What the colours now say is progress rather than category. Working is
    /// neutral, the second goal takes the accent so the handover is visible,
    /// and finishing everything turns it green — the same green that means
    /// correct, which is the only other place the app says "that is done".
    private var heroTint: Color {
        if allMet { return Palette.success }
        return questionsMet ? Palette.accent : Palette.emphasis
    }

    /// What is still owed, in the units of whichever goal is still open. The
    /// label underneath names the unit; the arc behind it carries the goal's
    /// tint, so which goal is being counted down is still said without a word
    /// for it even though the figure itself is now plain.
    ///
    /// Centred and set large in the display face. Freed from the ring, the
    /// figure has to carry the hero position on its own, so it is bigger than
    /// the 46pt it was inside one — the ring was doing half that work.
    @ViewBuilder
    private var headline: some View {
        if allMet {
            VStack(spacing: 4) {
                Image(systemName: "checkmark")
                    .font(.system(size: 46, weight: .bold))
                    .foregroundStyle(Palette.success)
                Text(showsQuickThink ? "Both goals met" : "Goal met for today")
                    .font(.appCallout)
                    .foregroundStyle(Palette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        } else {
            let onQuestionsStill = !questionsMet
            let remaining = onQuestionsStill
                ? max(0, questionsGoal - questionsDone)
                : max(0, quickThinkGoal - quickThinkDone)
            VStack(spacing: -2) {
                // The display face, and the plain text colour rather than the
                // goal's tint. `Palette.textPrimary` rather than a literal
                // white: it is #F2F5F9 in dark and #0F1B2D in light, so a hard
                // white here would be a near-invisible figure on the light
                // canvas. The arc still carries the tint, so the pairing of
                // colour to goal is not lost — it moved to the shape.
                CountingNumber(value: Double(remaining),
                               font: .appDisplay(60),
                               color: Palette.textPrimary)
                Text(onQuestionsStill
                     ? "question\(remaining == 1 ? "" : "s") left today"
                     : "quick think\(remaining == 1 ? "" : "s") left today")
                    .font(.appCallout)
                    .foregroundStyle(Palette.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
    }

    /// The whole day as one fraction.
    ///
    /// Counted in items rather than in goals, so ten questions and one Quick
    /// Think fill eleven elevenths between them and the sweep is proportional
    /// to the work. Averaging the two goals' percentages instead would make a
    /// single Quick Think worth as much as ten questions.
    private var dayProgress: Double {
        let done = questionsDone + (showsQuickThink ? quickThinkDone : 0)
        let goal = max(1, questionsGoal) + (showsQuickThink ? max(1, quickThinkGoal) : 0)
        return min(1, Double(done) / Double(goal))
    }

    // MARK: Rows

    /// The goal cards' surface: a plain card, same as everything else.
    ///
    /// It used to carry a wash and a border in the goal's own tint, on the
    /// argument that two identical grey panels would not read as the questions
    /// card and the Quick Think card. That argument was about the *surface*
    /// when it should have been about the contents: the row already carries a
    /// tinted glyph, a title and its own figures, and those are what a student
    /// reads. The tint parameter stays because `goalRow` still colours the
    /// glyph with it — that is the key linking a row to its half of the arc.
    private func tintedCard(_ tint: Color) -> some View {
        RoundedRectangle(cornerRadius: 20, style: .continuous)
            .fill(Palette.card)
            .shadow(color: Palette.shadow.opacity(0.06), radius: 16, x: 0, y: 6)
    }

    /// The whole row is the control. Two full-width buttons were the heaviest
    /// thing on the screen and neither was the point; a tinted glyph carries
    /// the affordance and doubles as the key linking the row to its arc.
    private func goalRow(title: String,
                         symbol: String,
                         tint: Color,
                         done: Int,
                         goal: Int,
                         met: Bool,
                         action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: 11) {
                ZStack {
                    Circle().fill(tint.opacity(met ? 0.14 : 0.18))
                    Image(systemName: met ? "checkmark" : "play.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(met ? Palette.success : tint)
                }
                .frame(width: 36, height: 36)

                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.appBodyMedium)
                        .foregroundStyle(Palette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text("\(done) of \(goal)")
                        .font(.appCaption)
                        .foregroundStyle(Palette.textTertiary)
                        .monospacedDigit()
                }

                Spacer(minLength: 0)
            }
            .padding(.vertical, 9)
            .padding(.horizontal, 11)
            .frame(maxWidth: .infinity, alignment: .leading)
            // Tinted to the goal, not to whether it is met: the card keeps
            // being the questions card all day. The glyph turning green with
            // a checkmark is what reports the state, and having the whole
            // surface change colour underneath it said the same thing twice.
            .background(tintedCard(tint))
        }
        .buttonStyle(PressableButtonStyle(scale: 0.98, haptic: false))
        .accessibilityLabel("\(title), \(done) of \(goal)")
        .accessibilityHint(met ? "Goal met. Double tap for more."
                               : "Double tap to start.")
    }
}
