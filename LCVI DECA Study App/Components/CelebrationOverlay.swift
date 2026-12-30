//
//  CelebrationOverlay.swift
//  LCVI DECA Study App
//
//  Goal completion, streak freezes and achievement unlocks.
//
//  The badge enters from the bottom, spins, bounces and settles. Haptics match
//  the launch, each bounce and the final state.
//
//  Tap anywhere to dismiss. An achievement is put away rather than dismissed:
//  the badge turns over into its card, a wallet pocket rises, and the card is
//  tucked in before the app continues. Reduce Motion and VoiceOver collapse
//  the whole thing to a fade.
//

import SwiftUI

struct CelebrationOverlay: View {
    let event: AppEvent
    /// When the achievement was really earned. Asked once, as the entrance
    /// starts, rather than on every render.
    var earnedDate: () -> Date? = { nil }
    var onDismiss: () -> Void

    @Environment(\.glassReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    // Animation state
    @State private var backdrop: Double = 0
    @State private var offsetY: CGFloat = 560
    @State private var spin: Double = 0
    @State private var tilt: Double = 15
    @State private var scale: CGFloat = 0.72
    @State private var glow: Double = 0
    @State private var ringScale: CGFloat = 0.55
    @State private var ringOpacity: Double = 0
    @State private var textShown = false
    @State private var hintShown = false
    @State private var shineX: CGFloat = -1
    @State private var dismissing = false
    /// The entrance. Throwing, so cancelling it (a dismissal, a stow, the
    /// view going away) ends it at the next beat. With `try?` the sleeps
    /// swallowed the cancellation and every remaining beat, haptics and text
    /// included, ran at once over the exit.
    @State private var sequence: Task<Void, Error>?
    /// The event id the current choreography belongs to. SwiftUI reuses this
    /// view when one queued event replaces another, which keeps every `@State`
    /// above, including `dismissing`, so `run()` must reset it.
    @State private var startedFor: String?

    // Putting an achievement away
    /// Where the badge sits at rest, in global space: where the card turns over.
    @State private var badgeCenter: CGPoint?
    /// Nil until the student taps an achievement; then the card's progress
    /// from the badge into its pocket.
    @State private var stowStage: WalletStowScene.Stage?
    @State private var walletRise: CGFloat = 0
    @State private var walletSink: CGFloat = 0
    @State private var stowAdded = false
    /// The ceremony around the card, which grows with the tier.
    @State private var fx = StowFX()
    /// False while the badge is still spinning and bouncing in. An
    /// achievement ignores taps until then, so the card never takes over a
    /// badge caught mid-flight.
    @State private var landed = false
    /// The date the card goes in with, and whether this is a badge replayed
    /// from Progress, which is already in the wallet, rather than a new one.
    @State private var earnedAt: Date?
    @State private var replay = false
    /// True when the student already tapped this event away on another host,
    /// which is still playing the exit out. Nothing to show, nothing to tap.
    @State private var handedOff = false

    private let badgeSize: CGFloat = 132
    /// Fifteen turns. Kept in one place so the animation and the motion blur
    /// can't drift apart.
    private let totalSpin: Double = 15 * 360

    // MARK: - Content per event

    private var symbol: String {
        switch event {
        case .goalCompleted:        return "checkmark"
        case .freezeEarned:         return "snowflake"
        case .achievement(let def): return def.symbol
        }
    }

    /// Everything here is drawn on the blue, where the only light is white.
    private var tint: Color { .white }

    private var eyebrow: String {
        switch event {
        case .goalCompleted: return "Daily goal"
        case .freezeEarned:  return "Reward earned"
        case .achievement(let def): return replay ? "\(def.tier.title) badge" : "New badge · \(def.tier.title)"
        }
    }

    private var title: String {
        switch event {
        case .goalCompleted:        return "Daily goal complete"
        case .freezeEarned:         return "Streak freeze earned"
        case .achievement(let def): return def.title
        }
    }

    private var message: String {
        switch event {
        case .goalCompleted(let streak):
            return streak > 1
                ? "You have met your goal for \(streak) days in a row. Meet tomorrow's goal to extend your streak."
                : "Your streak is now one day. Meet tomorrow's goal to make it two."
        case .freezeEarned(let total):
            return total == 1
                ? "You now have 1 freeze. It protects your streak if you miss a day."
                : "You now have \(total) freezes. Each one protects your streak for a missed day."
        case .achievement(let def):
            return def.detail
        }
    }

    /// Gold events get one extra beat of celebration at the end.
    private var isGold: Bool {
        switch event {
        case .goalCompleted:        return false
        case .freezeEarned:         return true
        case .achievement(let def): return def.isGold
        }
    }

    // MARK: - Body

    var body: some View {
        ZStack {
            background
            badgeStack
        }
        .overlay {
            if case .achievement(let def) = event, let stage = stowStage {
                WalletStowScene(definition: def,
                                earned: earnedAt ?? Date(),
                                replay: replay,
                                origin: badgeCenter,
                                startWidth: badgeSize * 1.12,
                                stage: stage,
                                rise: walletRise,
                                sink: walletSink,
                                added: stowAdded,
                                fx: fx)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .opacity(handedOff ? 0 : 1)
        .statusInk(overBlue: true)
        .contentShape(Rectangle())
        .onTapGesture { advance() }
        .allowsHitTesting(!handedOff)
        .onAppear(perform: run)
        .onChange(of: event.id) { _ in run() }
        // Forgetting the start lets a view that comes back with the same
        // identity show the event again rather than sit un-landed, where an
        // achievement ignores every tap.
        .onDisappear {
            sequence?.cancel()
            startedFor = nil
        }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits([.isModal, .isButton])
        .accessibilityLabel("\(eyebrow.capitalized). \(title). \(message)")
        .accessibilityHint("Double tap to continue")
        .accessibilityAction { advance() }
        .accessibilityHidden(handedOff)
        .onPreferenceChange(BadgeCenterKey.self) { center in
            if let center { badgeCenter = center }
        }
    }

    /// True when a tap puts the badge in the wallet rather than dismissing it.
    private var stows: Bool {
        guard case .achievement = event else { return false }
        return !reduceMotion && !voiceOver
    }

    private var hint: String {
        guard stows else { return "Continue" }
        return replay ? "Put it back" : "Put it in the wallet"
    }

    private var background: some View {
        ZStack {
            // Keep the background opaque while the badge is on screen.
            HeroBackground(fullPage: true)
            RadialGradient(colors: [tint.opacity(0.22 * glow), .clear],
                           center: .center,
                           startRadius: 8,
                           endRadius: 340)
            // The lights going down for an Epic or Legendary card, so white
            // light reads in both schemes.
            Palette.heroTop.opacity(fx.dim)
        }
        .opacity(backdrop)
        .ignoresSafeArea()
    }

    /// Measured to fit an iPhone 8 up to the top of the standard range. At
    /// the accessibility sizes the caption alone can outgrow the screen, so
    /// the stack scrolls there rather than spilling off both ends (§5b).
    private var badgeStack: some View {
        AXGate { isAX in
            if isAX {
                GeometryReader { geo in
                    ScrollView(showsIndicators: false) {
                        stackContent
                            .frame(minHeight: geo.size.height)
                    }
                }
            } else {
                stackContent
            }
        }
    }

    private var stackContent: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)

            ZStack {
                expandingRings
                badge
            }
            .offset(y: offsetY)
            // Outside the offset, so this reads where the badge rests rather
            // than wherever the entrance has it.
            .background(
                GeometryReader { proxy in
                    let frame = proxy.frame(in: .global)
                    Color.clear.preference(key: BadgeCenterKey.self,
                                           value: CGPoint(x: frame.midX, y: frame.midY))
                }
            )

            Spacer(minLength: 0)
                .frame(height: 26)

            caption
                .opacity(textShown ? 1 : 0)
                .offset(y: textShown ? 0 : 18)

            Spacer(minLength: 0)

            // Drawn as the button it looks like, though a tap anywhere does
            // the same: the whole screen takes it.
            Text(hint)
                .font(.appHeadline)
                .foregroundStyle(Palette.heroInk)
                .frame(maxWidth: .infinity, minHeight: 58)
                .background(Capsule(style: .continuous).fill(.white))
                .opacity(hintShown ? 1 : 0)
                .padding(.horizontal, -16)
                .padding(.bottom, 16)
        }
        .padding(.horizontal, 32)
    }

    // MARK: - Badge

    /// The entrance modifiers wrap `TiltCard` so the full card spins before it
    /// becomes interactive. `onTap` also lets the badge dismiss the overlay;
    /// its drag gesture would otherwise consume the tap.
    private var badge: some View {
        TiltCard(maxAngle: 16,
                 cornerRadius: badgeSize * 0.28,
                 onTap: { advance() }) {
            badgeFace
        }
        // The card takes over once the badge has turned edge-on.
        .opacity(stowStage == nil || stowStage == .edgeOn ? 1 : 0)
        .frame(width: badgeSize, height: badgeSize)
        .modifier(TopSpin(angle: spin, total: totalSpin))
        .rotation3DEffect(.degrees(tilt), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
        .shadow(color: Palette.heroTop.opacity(0.45 * glow), radius: 26, y: 14)
        .scaleEffect(scale)
    }

    /// An achievement's tile is made of what its card in the wallet is made
    /// of. A goal or a freeze has no tier, so its tile is white.
    private var badgeFace: some View {
        let shape = RoundedRectangle(cornerRadius: badgeSize * 0.28, style: .continuous)
        var finish: CardFinish?
        if case .achievement(let def) = event { finish = CardFinish(def.tier) }
        return ZStack {
            shape.fill(finish.map { AnyShapeStyle($0.gradient) } ?? AnyShapeStyle(Color.white))

            shape.fill(RadialGradient(colors: [Palette.heroGlow.opacity(finish == nil ? 0.18 : 0.4), .clear],
                                      center: UnitPoint(x: 0.95, y: 0.02),
                                      startRadius: 0, endRadius: badgeSize * 0.8))

            shape.strokeBorder(finish == .midnight ? Palette.heroGlow : .white.opacity(0.3),
                               lineWidth: finish == .midnight ? 2 : 1)

            Image(systemName: symbol)
                .font(.system(size: badgeSize * 0.40, weight: .medium))
                .foregroundStyle(finish?.ink ?? Palette.heroBright)

            shape
                .fill(
                    LinearGradient(colors: [.clear,
                                            .white.opacity(0.34),
                                            .clear],
                                   startPoint: .topLeading,
                                   endPoint: .bottomTrailing)
                )
                .offset(x: shineX * badgeSize * 1.6)
                .allowsHitTesting(false)
        }
        .frame(width: badgeSize, height: badgeSize)
        .clipShape(shape)
    }

    private var expandingRings: some View {
        ZStack {
            ForEach(0..<2, id: \.self) { index in
                Circle()
                    .strokeBorder(tint.opacity(ringOpacity * (index == 0 ? 1 : 0.55)), lineWidth: 2)
                    .frame(width: badgeSize * 1.25, height: badgeSize * 1.25)
                    .scaleEffect(ringScale + CGFloat(index) * 0.28)
            }
        }
        .allowsHitTesting(false)
    }

    private var caption: some View {
        VStack(spacing: 9) {
            Text(eyebrow)
                .font(.appBodyMedium)
                .foregroundStyle(.white)

            if case .achievement(let def) = event {
                SegmentBar(total: AchievementTier.allCases.count, done: def.tier.rawValue, height: 6)
                    .frame(width: 132)
                    .padding(.top, 3)
            }

            if case .achievement(let def) = event, let figure = def.leadingFigure {
                // A badge for a number is about the number.
                VStack(spacing: 0) {
                    TwoTone.hero(figure.value, figure.unit, size: 84)
                    Text(figure.rest)
                        .font(.appTitle)
                        .tracking(-0.6)
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                Text(title)
                    .font(.appLargeTitle)
                    .tracking(-1)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .axScale(0.7)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 5)
            }

            Text(message)
                .font(.appBody)
                .foregroundStyle(Palette.heroText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Choreography

    private func run() {
        guard startedFor != event.id else { return }
        startedFor = event.id
        sequence?.cancel()
        resetState()
        // The celebration is modal; move VoiceOver onto it rather than leave
        // focus on the screen underneath.
        if voiceOver { UIAccessibility.post(notification: .screenChanged, argument: nil) }

        if case .achievement = event {
            let earned = earnedDate()
            // A new badge is earned the moment it is queued. One earned well
            // before that is Progress replaying it, and it is already in the
            // wallet.
            let queued = CelebrationLedger.queuedAt[event.id] ?? Date()
            earnedAt = earned
            replay = earned.map { $0 < queued.addingTimeInterval(-5) } ?? false
        }

        // Every host mounts its own copy of this view. When the host changes
        // (a cover closing over the root, a results cover opening), the new
        // copy picks up where the event is rather than starting it again.
        if CelebrationLedger.released == event.id {
            handedOff = true
            return
        }
        if CelebrationLedger.started == event.id {
            showLanded()
            return
        }
        CelebrationLedger.started = event.id

        SoundEffects.celebration()

        guard !reduceMotion else {
            offsetY = 0
            landed = true
            // A whole number of turns renders identically to 0 and leaves the
            // blur at rest.
            spin = totalSpin
            tilt = 0
            withAnimation(.easeOut(duration: 0.22)) {
                backdrop = 1
                scale = 1.12
                glow = 1
                textShown = true
                hintShown = true
            }
            Haptics.success()
            return
        }

        sequence = Task { @MainActor in
            // Launch —––––––––––––––––––––––––––––––––––––––––––––––––––––––
            withAnimation(.easeOut(duration: 0.20)) { backdrop = 1 }
            // Fifteen turns, landing on an exact multiple of 360° so the badge
            // finishes facing forward. The curve is deliberately flatter than a
            // stock ease-out: a steeper one front-loads two thirds of the turns
            // into the first ~120ms, where they're too fast to see at all.
            withAnimation(.timingCurve(0.2, 0.55, 0.3, 1.0, duration: 1.0)) { spin = totalSpin }
            withAnimation(.easeOut(duration: 0.32)) {
                offsetY = -70          // overshoot above centre
                scale = 1.0
            }
            Haptics.impact(.medium, intensity: 0.75)

            // Fall to the first landing ––––––––––––––––––––––––––––––––––––
            try await sleep(0.32)
            withAnimation(.easeIn(duration: 0.16)) { offsetY = 0 }

            // Bounce 1; the heaviest hit
            try await sleep(0.16)
            Haptics.impact(.heavy, intensity: 1.0)
            withAnimation(.easeOut(duration: 0.14)) { offsetY = -44 }
            try await sleep(0.14)
            withAnimation(.easeIn(duration: 0.12)) { offsetY = 0 }

            // Bounce 2
            try await sleep(0.12)
            Haptics.impact(.medium, intensity: 0.7)
            withAnimation(.easeOut(duration: 0.09)) { offsetY = -18 }
            try await sleep(0.09)
            withAnimation(.easeIn(duration: 0.08)) { offsetY = 0 }

            // Bounce 3
            try await sleep(0.08)
            Haptics.impact(.light, intensity: 0.5)
            withAnimation(.easeOut(duration: 0.06)) { offsetY = -6 }
            try await sleep(0.06)
            withAnimation(.easeIn(duration: 0.05)) { offsetY = 0 }

            // Settle
            try await sleep(0.05)
            Haptics.impact(.light, intensity: 0.3)
            landed = true

            // Present —––––––––––––––––––––––––––––––––––––––––––––––––––––
            try await sleep(0.05)
            Haptics.success()
            withAnimation(.spring(response: 0.30, dampingFraction: 0.5)) {
                scale = 1.28
                glow = 1
                tilt = 0        // the top settles upright as it presents itself
            }
            withAnimation(.easeOut(duration: 0.52)) {
                ringScale = 1.5
                ringOpacity = 0.9
            }
            withAnimation(.easeOut(duration: 0.52).delay(0.06)) { ringOpacity = 0 }

            try await sleep(0.18)
            withAnimation(.spring(response: 0.36, dampingFraction: 0.75)) { scale = 1.12 }
            withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) { textShown = true }

            // Shine + a final flourish for gold rewards
            try await sleep(0.14)
            shineX = -1
            withAnimation(.easeInOut(duration: 0.7)) { shineX = 1 }
            if isGold {
                Haptics.impact(.heavy, intensity: 0.55)
            }

            try await sleep(0.4)
            withAnimation(.easeIn(duration: 0.3)) { hintShown = true }
        }
    }

    /// The event as its entrance leaves it, without playing it: the entrance
    /// and the sound already ran on the host this one took over from.
    private func showLanded() {
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            offsetY = 0
            spin = totalSpin
            tilt = 0
            scale = 1.12
            landed = true
        }
        withAnimation(.easeOut(duration: 0.2)) {
            backdrop = 1
            glow = 1
            textShown = true
            hintShown = true
        }
    }

    private func sleep(_ seconds: Double) async throws {
        try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }

    /// Puts every animated property back to its pre-launch value. Explicitly
    /// unanimated: a dismissal may still be in flight when the next event
    /// arrives, and we don't want the reset to inherit its curve.
    private func resetState() {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            backdrop = 0
            offsetY = 560
            spin = 0
            tilt = 15
            scale = 0.72
            glow = 0
            ringScale = 0.55
            ringOpacity = 0
            textShown = false
            hintShown = false
            shineX = -1
            dismissing = false
            stowStage = nil
            walletRise = 0
            walletSink = 0
            stowAdded = false
            fx = StowFX()
            landed = false
            earnedAt = nil
            replay = false
            handedOff = false
        }
    }

    private func advance() {
        guard stows else { return dismiss() }
        guard landed else { return }
        stow()
    }

    /// The badge turns edge-on and comes round as its card, a wallet pocket
    /// rises from the bottom, the card lifts over the pocket and drops in,
    /// the wallet takes the weight, and it all sinks away before the app
    /// continues. **The ceremony climbs with the tier** (`StowFX`), the way
    /// §6a's companion climbs with the size of the thing: Common is the plain
    /// version, and a Legendary card comes down out of the dark in a beam.
    ///
    /// Not stored in `sequence`, which `onDisappear` cancels: once the student
    /// has tapped, the event has to be released even if the host changes
    /// mid-flight, as the plain dismissal's `asyncAfter` always was.
    private func stow() {
        guard !dismissing, case .achievement(let def) = event else { return }
        dismissing = true
        CelebrationLedger.released = event.id
        sequence?.cancel()
        SoundEffects.stop(.celebration)
        Haptics.tap()

        // Mounted at rest first: inserting the scene and animating it in the
        // same update would coalesce into one change with nothing to animate
        // from (§6).
        stowStage = .edgeOn
        fx = StowFX()

        withAnimation(.easeIn(duration: 0.18)) {
            textShown = false
            hintShown = false
            glow = 0
        }
        // The badge has landed (`advance` waits for it), but a tap in the
        // beat before it presents can still find it tipped back. Past
        // `totalSpin` the spin reports no speed, so the turn has no blur.
        withAnimation(.easeOut(duration: 0.12)) { tilt = 0 }
        withAnimation(.easeIn(duration: 0.16)) { spin = totalSpin + 90 }

        let tier = def.tier
        Task { @MainActor in
            switch tier {
            case .legendary: await stowFromAbove()
            case .epic:      await stowWithHover()
            case .rare:      await stowToss()
            case .uncommon:  await stowHop()
            case .common:    await stowPlain()
            }
            await land(tier)
            onDismiss()
        }
    }

    /// Common: the card comes round where the badge was and goes straight to
    /// the pocket. The plain version every other tier builds on.
    private func stowPlain() async {
        try? await sleep(0.03)
        withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { walletRise = 1 }

        try? await sleep(0.13)
        Haptics.impact(.light, intensity: 0.6)
        withAnimation(.spring(response: 0.42, dampingFraction: 0.72)) {
            stowStage = .faceUp
            fx.angle = 0
        }

        try? await sleep(0.44)
        withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) { stowStage = .overPocket }

        try? await sleep(0.38)
        withAnimation(.easeOut(duration: 0.2)) { fx.aura = 0 }
        withAnimation(.easeIn(duration: 0.2)) { stowStage = .tucked }
        try? await sleep(0.2)
    }

    /// Uncommon: the card comes round with a small hop and settles, two
    /// card-shaped ripples leave its edges, specks of light rise off it while
    /// the glint crosses it, and it goes in. One step up from Common and well
    /// short of Rare's toss: no spin, no stars, no sparks.
    private func stowHop() async {
        try? await sleep(0.03)
        withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { walletRise = 1 }
        try? await sleep(0.13)

        Haptics.impact(.light, intensity: 0.6)
        withAnimation(.spring(response: 0.42, dampingFraction: 0.72)) { fx.angle = 0 }
        withAnimation(.easeOut(duration: 0.24)) { stowStage = .hop }
        withAnimation(.easeOut(duration: 0.3)) { fx.aura = 0.55 }
        try? await sleep(0.24)
        withAnimation(.spring(response: 0.34, dampingFraction: 0.55)) { stowStage = .faceUp }
        try? await sleep(0.16)

        Haptics.impact(.soft, intensity: 0.55)
        withAnimation(.linear(duration: 1.0)) { fx.flourish = 1 }
        try? await sleep(0.12)
        fx.sheen = -1
        withAnimation(.easeInOut(duration: 0.6)) { fx.sheen = 1 }
        try? await sleep(0.5)

        withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) { stowStage = .overPocket }
        try? await sleep(0.38)
        withAnimation(.easeOut(duration: 0.2)) { fx.aura = 0 }
        withAnimation(.easeIn(duration: 0.2)) { stowStage = .tucked }
        try? await sleep(0.2)
    }

    /// Rare: tossed like a coin. The card comes round and flies up, turning
    /// twice, falls back and is caught with a tap and a small bounce. Stars
    /// twinkle round its edges while the light crosses it, and it goes into
    /// the pocket fast enough to land hard. Everything stays on the page,
    /// with the lights up, which is what keeps it below Epic.
    private func stowToss() async {
        try? await sleep(0.03)
        withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { walletRise = 1 }
        try? await sleep(0.13)

        // Up: two turns, blurred while they are fast.
        Haptics.impact(.light, intensity: 0.7)
        fx.angleTotal = 720
        withAnimation(.timingCurve(0.15, 0.55, 0.3, 1, duration: 0.85)) { fx.angle = 720 }
        withAnimation(.timingCurve(0.2, 0.8, 0.4, 1, duration: 0.42)) { stowStage = .toss }
        for strength in [0.5, 0.42, 0.34] {
            try? await sleep(0.14)
            Haptics.impact(.light, intensity: strength)
        }

        // Down, and caught.
        withAnimation(.timingCurve(0.6, 0, 0.9, 0.6, duration: 0.3)) { stowStage = .faceUp }
        try? await sleep(0.3)
        Haptics.impact(.medium, intensity: 0.85)
        withAnimation(.spring(response: 0.18, dampingFraction: 0.6)) { fx.cardScale = 1.06 }
        withAnimation(.easeOut(duration: 0.3)) { fx.aura = 0.8 }
        fx.glints = 0
        withAnimation(.linear(duration: 0.95)) { fx.glints = 1 }
        try? await sleep(0.12)
        withAnimation(.spring(response: 0.3, dampingFraction: 0.55)) { fx.cardScale = 1 }
        fx.sheen = -1
        withAnimation(.easeInOut(duration: 0.55)) { fx.sheen = 1 }
        try? await sleep(0.55)

        withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) { stowStage = .overPocket }
        try? await sleep(0.32)
        withAnimation(.easeOut(duration: 0.16)) { fx.aura = 0 }
        withAnimation(.easeIn(duration: 0.15)) { stowStage = .tucked }
        try? await sleep(0.15)
    }

    /// Epic: the lights go down, and the card rises to the middle of the
    /// screen into two layers of rays turning opposite ways. Three comets
    /// circle it on a tilted ring, passing behind it and in front, then
    /// spiral in. When they reach it the card flares, a ring leaves it, and
    /// it drops into the pocket charged.
    private func stowWithHover() async {
        withAnimation(.easeOut(duration: 0.45)) { fx.dim = 0.45 }
        try? await sleep(0.16)

        Haptics.impact(.light, intensity: 0.7)
        fx.angleTotal = 360
        withAnimation(.timingCurve(0.2, 0.6, 0.3, 1, duration: 0.95)) { fx.angle = 360 }
        withAnimation(.spring(response: 0.42, dampingFraction: 0.72)) { stowStage = .faceUp }
        try? await sleep(0.2)
        withAnimation(.spring(response: 0.6, dampingFraction: 0.78)) { stowStage = .hover }
        withAnimation(.spring(response: 0.7, dampingFraction: 0.75)) {
            fx.rays = 1
            fx.aura = 0.9
        }
        withAnimation(.linear(duration: 2.6)) { fx.rayTurn = 80 }
        withAnimation(.easeOut(duration: 0.4)) { fx.orbitOpacity = 1 }
        withAnimation(.linear(duration: 2.0)) { fx.orbit = 1 }
        try? await sleep(0.45)
        fx.sheen = -1
        withAnimation(.easeInOut(duration: 0.65)) { fx.sheen = 1 }
        withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { walletRise = 1 }
        Haptics.impact(.soft, intensity: 0.5)
        try? await sleep(0.55)

        // The comets spiral in, and the haptics quicken with them.
        withAnimation(.easeIn(duration: 0.55)) { fx.converge = 1 }
        for (delay, strength) in [(0.18, 0.45), (0.14, 0.6), (0.12, 0.75), (0.11, 0.9)] {
            try? await sleep(delay)
            Haptics.impact(.soft, intensity: strength)
        }

        // The charge: the card flares, a ring leaves it, the rays flare out.
        fx.pulse = 0
        fx.pulseOpacity = 1
        try? await sleep(0.02)
        Haptics.impact(.rigid, intensity: 1.0)
        fx.orbitOpacity = 0
        withAnimation(.easeOut(duration: 0.07)) { fx.cardGlow = 0.65 }
        withAnimation(.easeOut(duration: 0.6)) {
            fx.pulse = 1
            fx.pulseOpacity = 0
        }
        withAnimation(.easeOut(duration: 0.25)) { fx.rays = 1.25 }
        try? await sleep(0.08)
        withAnimation(.easeOut(duration: 0.45)) { fx.cardGlow = 0 }
        try? await sleep(0.3)

        withAnimation(.easeOut(duration: 0.3)) { fx.rays = 0 }
        withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) { stowStage = .overPocket }
        try? await sleep(0.38)
        withAnimation(.easeOut(duration: 0.2)) { fx.aura = 0 }
        withAnimation(.easeIn(duration: 0.2)) { stowStage = .tucked }
        try? await sleep(0.2)
    }

    /// Legendary: the room goes dark, a beam of light opens from the top of
    /// the screen, and the card flies down it on its own wings, under a halo,
    /// with motes drifting through the light. The wings are open from the
    /// moment it appears and beat once every 0.8s; the card rises on each
    /// downstroke and sinks on the upstroke, which is what makes it read as
    /// held up by them rather than as a card with wings drawn behind it. It
    /// stays face on the whole way, since a spinning angel is a toy. Each
    /// downstroke is a haptic, building until it lands, and the wings keep
    /// beating until the moment it slides into the pocket.
    private func stowFromAbove() async {
        let beat = 0.8
        withAnimation(.easeOut(duration: 0.55)) { fx.dim = 0.62 }
        try? await sleep(0.2)

        // Off the top of the screen, face on and wings open, before anything
        // can see it.
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            stowStage = .heaven
            fx.angle = 0
            fx.angleTotal = 0
            fx.halo = 1
            fx.wings = 1
            fx.flap = 0
            fx.cardScale = 0.72
        }
        withAnimation(.easeOut(duration: 0.7)) {
            fx.beam = 1
            fx.moteOpacity = 1
        }
        withAnimation(.linear(duration: 4.2)) { fx.motes = 1 }
        // Seven beats, which outlasts the flight; the wings fold before the
        // last one would land.
        withAnimation(.linear(duration: beat * 7)) { fx.flap = 7 }
        try? await sleep(0.35)

        // The descent: slow, and slowing, beating all the way down. A tap on
        // each downstroke, which starts on every whole beat.
        withAnimation(.timingCurve(0.3, 0.05, 0.25, 1, duration: 2.3)) { stowStage = .hover }
        withAnimation(.easeInOut(duration: 1.2).delay(0.8)) { fx.aura = 1 }
        try? await sleep(beat - 0.35)
        Haptics.impact(.soft, intensity: 0.35)
        try? await sleep(beat)
        Haptics.impact(.soft, intensity: 0.45)
        try? await sleep(beat)
        Haptics.impact(.soft, intensity: 0.6)
        withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { walletRise = 1 }
        fx.sheen = -1
        withAnimation(.easeInOut(duration: 0.7)) { fx.sheen = 1 }
        try? await sleep(beat)
        Haptics.impact(.soft, intensity: 0.75)

        // Down to the pocket on the next downstroke, out of the light.
        withAnimation(.easeOut(duration: 0.35)) {
            fx.beam = 0.35
            fx.halo = 0
        }
        withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) { stowStage = .overPocket }
        try? await sleep(0.4)
        // The wings fold as it slides in, and it grows back to the width of
        // its pocket.
        withAnimation(.easeIn(duration: 0.25)) {
            fx.wings = 0
            fx.cardScale = 1
        }
        withAnimation(.easeOut(duration: 0.24)) { fx.aura = 0 }
        withAnimation(.easeIn(duration: 0.24)) { stowStage = .tucked }
        try? await sleep(0.24)
    }

    /// The landing, then the exit. Every tier dips the wallet; from Uncommon
    /// a ring leaves the lip, from Rare sparks fly off it, and from Epic the
    /// screen flashes. Colour follows the ground: the tier's own tint on the
    /// page, white once the lights are down.
    private func land(_ tier: AchievementTier) async {
        // Start values first, drawn for one frame before anything animates
        // away from them. Set and animated in the same update, SwiftUI sees
        // only the end (§6), which is how the rings and sparks went unseen.
        if tier >= .uncommon {
            fx.ring = 0
            fx.ringOpacity = 1
        }
        if tier >= .rare {
            fx.lipGlow = 1
            fx.ring2 = 0
            fx.ring2Opacity = 0.8
            fx.burst = 0
            fx.burstOpacity = 1
        }
        try? await sleep(0.02)

        if tier >= .epic {
            Haptics.impact(.heavy, intensity: 1.0)
            Haptics.success()
        } else if tier == .rare {
            Haptics.impact(.heavy, intensity: 0.9)
        } else {
            Haptics.impact(.medium, intensity: 0.8)
        }
        if tier == .legendary { SoundEffects.celebration() }

        // The wallet takes more weight the rarer the card: Common 7pt, then 9, then 11.
        withAnimation(.easeOut(duration: 0.08)) { walletSink = tier >= .epic ? 11 : tier >= .uncommon ? 9 : 7 }
        withAnimation(.spring(response: 0.34, dampingFraction: 0.72)) { stowAdded = true }
        if tier >= .uncommon {
            withAnimation(.easeOut(duration: tier >= .epic ? 0.75 : 0.55)) {
                fx.ring = 1
                fx.ringOpacity = 0
            }
        }
        if tier >= .rare {
            withAnimation(.easeOut(duration: 0.7)) { fx.lipGlow = 0 }
            withAnimation(.easeOut(duration: 0.8).delay(0.1)) {
                fx.ring2 = 1
                fx.ring2Opacity = 0
            }
            withAnimation(.timingCurve(0.1, 0.7, 0.3, 1, duration: tier >= .epic ? 1.1 : 0.8)) { fx.burst = 1 }
            withAnimation(.easeIn(duration: tier >= .epic ? 1.1 : 0.8)) { fx.burstOpacity = 0 }
        }
        if tier >= .epic {
            withAnimation(.easeOut(duration: 0.06)) { fx.flash = tier == .legendary ? 0.55 : 0.3 }
        }
        try? await sleep(0.08)
        withAnimation(.spring(response: 0.32, dampingFraction: 0.55)) { walletSink = 0 }
        if tier >= .epic {
            withAnimation(.easeOut(duration: 0.5)) {
                fx.flash = 0
                fx.beam = 0
                fx.moteOpacity = 0
            }
        }

        // Rarer cards are held a moment longer before they go.
        let hold: Double
        switch tier {
        case .common, .uncommon: hold = 0.52
        case .rare:              hold = 0.7
        case .epic:              hold = 0.85
        case .legendary:         hold = 1.1
        }
        try? await sleep(hold)
        withAnimation(.easeIn(duration: 0.32)) {
            walletSink = 900
            backdrop = 0
            fx.dim = 0
        }
        try? await sleep(0.32)
    }

    private func dismiss() {
        guard !dismissing else { return }
        dismissing = true
        CelebrationLedger.released = event.id
        sequence?.cancel()
        SoundEffects.stop(.celebration)
        Haptics.tap()

        guard !reduceMotion else {
            onDismiss()
            return
        }
        withAnimation(.easeIn(duration: 0.22)) {
            backdrop = 0
            scale = 0.86
            offsetY = 40
            textShown = false
            hintShown = false
            glow = 0
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22, execute: onDismiss)
    }
}

// MARK: - Into the wallet

/// Optional, and reduced by keeping what is already there. **SwiftUI calls
/// `reduce` for every sibling, including the ones that never set the key**,
/// and hands those the default. With a plain `CGPoint` and
/// `value = nextValue()`, the caption and the hint laid out after the badge
/// each replaced its centre with `.zero`, and the card came round in the
/// top-left corner, mostly off the screen. `CoinWalletAnchorKey` and
/// `AIRevealSourceKey` already had it right.
private struct BadgeCenterKey: PreferenceKey {
    static let defaultValue: CGPoint? = nil
    static func reduce(value: inout CGPoint?, nextValue: () -> CGPoint?) {
        value = nextValue() ?? value
    }
}

/// Everything around the card as it goes in, beyond the card and the wallet
/// themselves. All zero for a Common card, which is the plain version; each
/// tier up switches on more of it. `CelebrationOverlay.stow()` walks these
/// through their beats and `WalletStowScene` only draws them.
struct StowFX {
    /// The lights going down, behind everything. Epic and Legendary, so the
    /// white light that follows reads on a light page as well as a dark one.
    var dim: Double = 0
    /// The Legendary beam from the top of the screen.
    var beam: Double = 0
    /// A glow behind the card.
    var aura: Double = 0
    /// A band of light across the card's face, from -1 (off the left) to 1.
    var sheen: CGFloat = -1
    /// The card's turn about its vertical axis, in degrees. It comes round
    /// from edge-on at -90.
    var angle: Double = -90
    /// Where the turn ends, so `TopSpin` can blur it while it is fast.
    var angleTotal: Double = 0
    /// Epic's rays turning behind the card: two layers, turning opposite
    /// ways, that grow out from the card as they appear.
    var rays: Double = 0
    var rayTurn: Double = 0
    /// Epic's three comets circling the card: how far round they have gone
    /// (one unit is two turns), how far they have spiralled in, and how
    /// bright they are.
    var orbit: Double = 0
    var converge: Double = 0
    var orbitOpacity: Double = 0
    /// Epic's charge: the card lights up as the comets reach it, and a ring
    /// leaves it.
    var cardGlow: Double = 0
    var pulse: Double = 0
    var pulseOpacity: Double = 0
    /// Legendary's halo over the card on the way down.
    var halo: Double = 0
    /// Legendary's wings: 0 folded away behind the card, 1 spread.
    var wings: Double = 0
    /// Legendary's wingbeats, counted: each whole number is one beat, and the
    /// card rises on each downstroke and sinks on the upstroke.
    var flap: Double = 0
    /// The card's size while it is in the air. Legendary flies at 0.72, which
    /// is what leaves a full downstroke room on the smallest phone.
    var cardScale: CGFloat = 1
    /// Legendary's motes drifting in the beam: how far they have drifted, 0...1.
    var motes: Double = 0
    var moteOpacity: Double = 0
    /// The ring that leaves the pocket's lip as the card lands, 0...1.
    var ring: Double = 0
    var ringOpacity: Double = 0
    /// A second, wider ring a beat behind the first. Rare and up.
    var ring2: Double = 0
    var ring2Opacity: Double = 0
    /// The pocket's lip lighting up as the card goes in. Rare and up.
    var lipGlow: Double = 0
    /// Rare's star glints twinkling round the card after the catch, 0...1.
    var glints: Double = 0
    /// Uncommon's flourish: two card-shaped ripples off its edges, then
    /// specks rising off its top, 0...1.
    var flourish: Double = 0
    /// Sparks off the lip, 0...1.
    var burst: Double = 0
    var burstOpacity: Double = 0
    /// A flash over the whole screen.
    var flash: Double = 0
}

/// The wallet an achievement goes into when its celebration is tapped: the
/// same card the wallet draws, so the one a student watches go in is the one
/// they find there.
///
/// A pure renderer. `CelebrationOverlay` walks `stage`, the offsets and `fx`
/// through their beats, and every position here is computed from them, so an
/// animated change to any of them interpolates the geometry in between.
/// Layered light, wallet, card, pocket front, so the card lies over the
/// wallet while it hovers and slides *behind* the pocket's lip as it goes in.
fileprivate struct WalletStowScene: View {
    enum Stage { case edgeOn, faceUp, hop, toss, heaven, hover, overPocket, tucked }

    let definition: AchievementDefinition
    /// When it was really earned, which the card prints. A replay from
    /// Progress goes back in with its own date, not this month's.
    let earned: Date
    /// A replay: the card was already in the wallet, so it goes *back*.
    let replay: Bool
    /// The badge's centre in global space, where the card turns over. Nil
    /// if it was never measured, and then the card turns over mid-screen,
    /// roughly where the badge sits, rather than anywhere near a corner.
    let origin: CGPoint?
    /// The badge's width on screen, which the card starts at.
    let startWidth: CGFloat
    let stage: Stage
    /// 0 is wholly below the screen, 1 is up.
    let rise: CGFloat
    /// Carries the wallet and the card down together: the dip as the card
    /// lands, and the exit.
    let sink: CGFloat
    let added: Bool
    let fx: StowFX

    /// The wallet above the card's top strip, which carries the title.
    private let header: CGFloat = 64
    /// The pocket's face below its lip, plus a margin.
    private let below: CGFloat = WalletMetrics.pocketFace + 24

    private var tier: AchievementTier { definition.tier }
    private var light: Color { .white }

    var body: some View {
        GeometryReader { geo in
            let frame = geo.frame(in: .global)
            let width = geo.size.width
            let cardWidth = WalletMetrics.cardWidth(in: width)
            let cardHeight = cardWidth / WalletMetrics.cardAspect
            let peek = WalletMetrics.cardPeek
            let visible = header + peek + below
            let top = geo.size.height - visible
            let drop = (1 - rise) * (visible + 80) + sink
            let tuckedY = top + header + cardHeight / 2
            let lip = CGPoint(x: width / 2, y: top + header + peek + sink)
            let center = cardCenter(frame: frame, size: geo.size,
                                    tuckedY: tuckedY, cardHeight: cardHeight)

            // **Every effect is mounted by tier, never by its own value.** An
            // `if fx.ring > 0` is false the moment an animation *to* 0 starts,
            // because the condition reads the target rather than the frame on
            // screen, so a fade-out removed the view at once and the wings
            // never folded. Mounted for the whole scene, an effect at 0 draws
            // nothing and costs a layer.
            ZStack(alignment: .topLeading) {
                if tier == .legendary {
                    beam(width: width, cardWidth: cardWidth,
                         bottom: geo.size.height * 0.36 + cardHeight)
                        .opacity(fx.beam)
                    MoteField(phase: fx.motes,
                              width: width, height: geo.size.height * 0.36 + cardHeight / 2,
                              spread: cardWidth * 0.7)
                        .opacity(fx.moteOpacity)
                }

                if tier == .epic {
                    rays(size: cardWidth * 2.1)
                        .position(center)
                        .opacity(min(1, fx.rays))
                }

                if tier == .epic {
                    // The half of the ring behind the card.
                    OrbitField(phase: fx.orbit, converge: fx.converge, front: false,
                               cardWidth: cardWidth, cardHeight: cardHeight)
                        .frame(width: cardWidth * 1.9, height: cardHeight * 3)
                        .position(center)
                        .opacity(fx.orbitOpacity)
                }

                if tier >= .uncommon {
                    RadialGradient(colors: [light.opacity(0.55), light.opacity(0.18), .clear],
                                   center: .center, startRadius: 0, endRadius: cardWidth * 0.8)
                        .frame(width: cardWidth * 1.6, height: cardWidth * 1.6)
                        .position(center)
                        .offset(y: sink)
                        .opacity(fx.aura)
                }

                panel(width: width, height: visible + 160)
                    .offset(y: top + drop)

                if tier == .legendary {
                    // Positioned like the card, so the wings follow it down.
                    WingPair(spread: fx.wings, phase: fx.flap,
                             cardWidth: cardWidth, cardHeight: cardHeight)
                        .frame(width: cardWidth * 1.9, height: cardHeight * 3)
                        .scaleEffect(fx.cardScale)
                        .modifier(FlightBob(phase: fx.flap, strength: fx.wings))
                        .position(center)
                        .offset(y: sink)
                }

                card(width: cardWidth, height: cardHeight)
                    .modifier(FlightBob(phase: fx.flap, strength: fx.wings))
                    .position(center)
                    .offset(y: sink)

                if tier == .epic {
                    // The half of the ring in front of it.
                    OrbitField(phase: fx.orbit, converge: fx.converge, front: true,
                               cardWidth: cardWidth, cardHeight: cardHeight)
                        .frame(width: cardWidth * 1.9, height: cardHeight * 3)
                        .position(center)
                        .opacity(fx.orbitOpacity)
                }

                if tier == .epic {
                    Circle()
                        .stroke(Color.white, lineWidth: 2.5)
                        .frame(width: cardWidth, height: cardWidth)
                        .scaleEffect(0.3 + 1.2 * fx.pulse)
                        .opacity(fx.pulseOpacity)
                        .position(center)
                }

                if tier == .uncommon {
                    FlourishField(progress: fx.flourish, cardWidth: cardWidth,
                                  cardHeight: cardHeight, color: light)
                        .frame(width: cardWidth * 1.9, height: cardHeight * 3)
                        .position(center)
                        .offset(y: sink)
                }

                if tier == .rare {
                    GlintField(progress: fx.glints, cardWidth: cardWidth,
                               cardHeight: cardHeight, color: light)
                        .frame(width: cardWidth * 1.9, height: cardHeight * 3)
                        .position(center)
                        .offset(y: sink)
                }

                if tier == .legendary {
                    halo(width: cardWidth * 0.5)
                        .modifier(FlightBob(phase: fx.flap, strength: fx.wings))
                        .position(x: center.x, y: center.y - cardHeight * fx.cardScale / 2 - 26)
                        .opacity(fx.halo)
                }

                // Long enough to run past the bottom of any phone.
                WalletPocketFront(height: cardHeight - peek + WalletMetrics.pocketFace + 160)
                    .frame(width: max(0, width - 2 * Metrics.gutter))
                    .offset(x: Metrics.gutter, y: top + header + peek + drop)

                if tier >= .rare {
                    // The pocket's lip catching the card's light.
                    Capsule()
                        .fill(light)
                        .frame(width: max(0, width - 2 * Metrics.gutter) * 0.92, height: 5)
                        .blur(radius: 4)
                        .opacity(fx.lipGlow)
                        .position(lip)
                }

                if tier >= .rare {
                    Ellipse()
                        .stroke(light, lineWidth: 1.5)
                        .frame(width: cardWidth * 1.45, height: 84)
                        .scaleEffect(0.3 + 0.7 * fx.ring2)
                        .opacity(fx.ring2Opacity)
                        .position(lip)
                }

                if tier >= .uncommon {
                    Ellipse()
                        .stroke(light, lineWidth: tier >= .epic ? 3 : 2)
                        .frame(width: cardWidth * (tier >= .epic ? 1.5 : 1.15),
                               height: tier >= .epic ? 90 : 60)
                        .scaleEffect(0.3 + 0.7 * fx.ring)
                        .opacity(fx.ringOpacity)
                        .position(lip)
                }

                if tier >= .rare {
                    SparkBurst(progress: fx.burst,
                               count: tier >= .legendary ? 44 : tier >= .epic ? 30 : 22,
                               reach: tier >= .epic ? cardWidth * 0.85 : cardWidth * 0.55,
                               spread: cardWidth * 0.8,
                               color: light)
                        .frame(width: width, height: geo.size.height)
                        .opacity(fx.burstOpacity)
                        .offset(x: 0, y: lip.y - geo.size.height / 2)
                }

                if tier >= .epic {
                    // Edge to edge, status bar included: a flash that stops at
                    // the safe area draws a band where it stops.
                    Color.white
                        .opacity(fx.flash)
                        .ignoresSafeArea()
                }
            }
        }
    }

    private func cardCenter(frame: CGRect, size: CGSize,
                            tuckedY: CGFloat, cardHeight: CGFloat) -> CGPoint {
        switch stage {
        case .edgeOn, .faceUp, .hop, .toss:
            let measured = origin.map { CGPoint(x: $0.x - frame.minX, y: $0.y - frame.minY) }
                ?? CGPoint(x: size.width / 2, y: size.height * 0.36)
            // Kept on the glass. At large text sizes, or with Display Zoom,
            // the badge can rest high enough that the card comes round, or
            // is tossed, past the top of the screen. The status bar counts as
            // room (`frame.minY` above this view), so a phone where it
            // already fitted is untouched.
            let highest = cardHeight / 2 - frame.minY + 4
            let lowest = size.height - cardHeight / 2 - 8
            let rest = CGPoint(x: measured.x, y: max(highest, min(measured.y, lowest)))
            // Uncommon's hop and Rare's toss: straight up above where it
            // came round, a little and a lot.
            switch stage {
            case .hop:  return CGPoint(x: rest.x, y: max(highest, rest.y - 28))
            case .toss: return CGPoint(x: rest.x, y: max(highest, rest.y - 90))
            default:    return rest
            }
        case .heaven:
            // Wholly above the top of the screen.
            return CGPoint(x: size.width / 2, y: -cardHeight)
        case .hover:
            return CGPoint(x: size.width / 2, y: size.height * 0.36)
        case .overPocket:
            // Clear of the lip, so the drop goes in rather than across.
            return CGPoint(x: size.width / 2,
                           y: tuckedY - (cardHeight - WalletMetrics.cardPeek) - 16)
        case .tucked:
            return CGPoint(x: size.width / 2, y: tuckedY)
        }
    }

    /// The card, turned by `TopSpin` so a fast Rare or Epic turn blurs and a
    /// slow Legendary one does not, with the sheen on its face.
    private func card(width: CGFloat, height: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: WalletMetrics.cardRadius, style: .continuous)
        return BadgeCardFace(status: AchievementStatus(definition: definition, unlockedAt: earned),
                             width: width)
            // The sheen. A band taller than the card, turned 20°, swept from
            // wholly off one side to wholly off the other. It sits in a
            // clear layer the size of the card and *that* is clipped: clipping
            // the band itself clips to the band's own frame, which is what
            // left only a strip down the middle of the card ever lit.
            .overlay {
                Color.clear
                    .overlay {
                        LinearGradient(colors: [.clear, .white.opacity(0.5), .clear],
                                       startPoint: .leading, endPoint: .trailing)
                            .frame(width: width * 0.42, height: height * 2)
                            .rotationEffect(.degrees(20))
                            .offset(x: fx.sheen * width * 0.95)
                    }
                    .clipShape(shape)
                    .allowsHitTesting(false)
            }
            // Epic's charge, lighting the whole face at once.
            .overlay {
                if tier == .epic {
                    shape.fill(Color.white.opacity(fx.cardGlow))
                }
            }
            // Flattened first, or the words cast a shadow of their own.
            .compositingGroup()
            .shadow(color: Palette.heroTop.opacity(0.45), radius: 8, x: 0, y: 3)
            .modifier(TopSpin(angle: fx.angle, total: fx.angleTotal,
                              blurs: tier != .legendary))
            .scaleEffect(stage == .edgeOn ? min(1, startWidth / width) : fx.cardScale)
    }

    /// A shaft of light, narrow at the top of the screen and wide where the
    /// card hovers, with a brighter core. Blurred, so it has no edges (§8.50).
    private func beam(width: CGFloat, cardWidth: CGFloat, bottom: CGFloat) -> some View {
        let shaft = { (topWidth: CGFloat, bottomWidth: CGFloat) -> Path in
            var p = Path()
            p.move(to: CGPoint(x: width / 2 - topWidth / 2, y: -120))
            p.addLine(to: CGPoint(x: width / 2 + topWidth / 2, y: -120))
            p.addLine(to: CGPoint(x: width / 2 + bottomWidth / 2, y: bottom))
            p.addLine(to: CGPoint(x: width / 2 - bottomWidth / 2, y: bottom))
            p.closeSubpath()
            return p
        }
        return ZStack {
            shaft(cardWidth * 0.55, cardWidth * 1.6)
                .fill(LinearGradient(colors: [Palette.heroGlow.opacity(0.85), Palette.heroGlow.opacity(0.35), .clear],
                                     startPoint: .top, endPoint: .bottom))
                .blur(radius: 22)
            shaft(cardWidth * 0.18, cardWidth * 0.7)
                .fill(LinearGradient(colors: [Palette.heroText.opacity(0.85), Palette.heroQuiet.opacity(0.2), .clear],
                                     startPoint: .top, endPoint: .bottom))
                .blur(radius: 10)
        }
        .allowsHitTesting(false)
    }

    /// Soft rays behind an Epic card, in two layers turning opposite ways, so
    /// the light shifts rather than simply rotating: twelve broad ones and
    /// eight fine ones between them. They grow out from the card as they
    /// appear, and flare past full size at the charge.
    private func rays(size: CGFloat) -> some View {
        func fan(count: Int, width: Double, strength: Double, offset: Double) -> some View {
            var stops: [Gradient.Stop] = []
            for i in 0..<count {
                let start = (Double(i) + offset) / Double(count)
                let w = width / Double(count)
                stops.append(.init(color: .clear, location: max(0, start)))
                stops.append(.init(color: .white.opacity(strength), location: min(1, start + w)))
                stops.append(.init(color: .clear, location: min(1, start + 2 * w)))
            }
            return Circle()
                .fill(AngularGradient(gradient: Gradient(stops: stops), center: .center))
                .mask(RadialGradient(colors: [.white, .white.opacity(0.4), .clear],
                                     center: .center, startRadius: size * 0.1, endRadius: size / 2))
                .frame(width: size, height: size)
        }
        return ZStack {
            fan(count: 12, width: 0.35, strength: 0.55, offset: 0)
                .rotationEffect(.degrees(fx.rayTurn))
            fan(count: 8, width: 0.18, strength: 0.4, offset: 0.25)
                .rotationEffect(.degrees(-fx.rayTurn * 1.4))
        }
        .scaleEffect(0.55 + 0.45 * fx.rays)
        .blur(radius: 3)
    }

    /// A ring of light over the card, drawn flat as an ellipse seen from the
    /// side, with a glow under a thin bright line.
    private func halo(width: CGFloat) -> some View {
        ZStack {
            Ellipse()
                .stroke(Color.white.opacity(0.7), lineWidth: 5)
                .blur(radius: 5)
            Ellipse()
                .stroke(Color.white, lineWidth: 1.6)
        }
        .frame(width: width, height: 16)
    }

    private func panel(width: CGFloat, height: CGFloat) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Wallet")
                .font(.appSans(22, weight: .medium))
            Spacer(minLength: 8)
            if added {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .decorative()
                    Text(replay ? "Put back" : "Added")
                        .font(.appFootnote.weight(.semibold))
                }
                .transition(.opacity.combined(with: .scale(scale: 0.8)))
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .foregroundStyle(.white)
        .padding(.horizontal, Metrics.gutter + 6)
        .padding(.top, 20)
        .frame(width: width, height: height, alignment: .top)
        .background(
            WalletBody()
                .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
                .shadow(color: Palette.heroTop.opacity(0.45), radius: 24, y: -4)
        )
    }
}

/// Three comets circling an Epic card on a ring tilted toward the viewer,
/// each with a tail that thins and fades behind it, spiralling in as
/// `converge` goes to 1. Drawn twice: once behind the card with the far half
/// of the ring, once in front with the near half, which is what makes the
/// ring go *round* the card rather than across it. `Animatable` over the
/// phase and the convergence (§8.10), and the three are spaced by arithmetic,
/// never by `hashValue` (§8.35).
fileprivate struct OrbitField: View, Animatable {
    var phase: Double
    var converge: Double
    let front: Bool
    let cardWidth: CGFloat
    let cardHeight: CGFloat

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(phase, converge) }
        set { phase = newValue.first; converge = newValue.second }
    }

    var body: some View {
        Canvas { ctx, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            // The ring's radius shrinks to a tenth as the comets spiral in,
            // and they speed up as it does, as a spiral into a centre would.
            let pull = 1 - 0.9 * converge * converge
            // 0.54 keeps the tilted ring on a 375pt phone: 172pt out from
            // the middle, which after the tilt reaches 182 against 187.5.
            // It clears the card's sides and crosses its face, which is what
            // a ring round a card seen from a little above does.
            let radius = Double(cardWidth) * 0.54 * pull
            let squash = 0.3
            let tilt = -18.0 * .pi / 180
            let turns = phase * 2 * 2 * .pi + converge * converge * 2 * .pi
            let tail = 16
            for comet in 0..<3 {
                for step in 0..<tail {
                    let lag = Double(step) * 0.055
                    let angle = turns + Double(comet) * 2 * .pi / 3 - lag
                    let depth = sin(angle)            // > 0 is the near half
                    if (depth >= 0) != front { continue }
                    let flatX = cos(angle) * radius
                    let flatY = sin(angle) * radius * squash
                    let x = center.x + flatX * cos(tilt) - flatY * sin(tilt)
                    let y = center.y + flatX * sin(tilt) + flatY * cos(tilt)
                    let fade = 1 - Double(step) / Double(tail)
                    // Nearer is bigger and brighter, farther smaller and dimmer.
                    let near = 0.75 + 0.25 * depth
                    let r = (3.2 * fade * fade + 0.5) * near
                    let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
                    ctx.fill(Path(ellipseIn: rect), with: .color(.white.opacity(fade * near)))
                    if step == 0 {
                        // A soft bloom round each head.
                        let g = r * 3.2
                        ctx.fill(Path(ellipseIn: CGRect(x: x - g, y: y - g, width: g * 2, height: g * 2)),
                                 with: .radialGradient(Gradient(colors: [.white.opacity(0.45 * near), .clear]),
                                                       center: CGPoint(x: x, y: y),
                                                       startRadius: 0, endRadius: g))
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// A pair of wings on a Legendary card, drawn feather by feather: a back row
/// of long primaries, a row of coverts over them, and short scapulars at the
/// shoulder, each a pointed leaf with a shaft, in white with a blurred copy
/// underneath for the glow. The lights are down whenever this shows, so white
/// reads in both schemes.
///
/// **It beats like a wing, not like a pendulum.** A beat is a fast downstroke
/// over the first 40% with the feathers fanned wide, then a slower upstroke
/// with them drawn in and the wing a little narrower, the way a bird cuts
/// through the air on the way back up. `FlightBob` moves the card in step:
/// up on the downstroke, down on the upstroke.
///
/// **Raised, and sized to the smallest phone.** The card flies at 0.72 of its
/// width, which on a 375pt phone puts each shoulder 96pt from the middle
/// with 91 to the edge. At the bottom of a downstroke the widest feather
/// reaches 82 of that; a wing spread flat could not fit at all.
///
/// `Animatable` over the spread and the beat, so it redraws every frame
/// either moves (§8.10).
fileprivate struct WingPair: View, Animatable {
    var spread: Double
    var phase: Double
    let cardWidth: CGFloat
    let cardHeight: CGFloat

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(spread, phase) }
        set { spread = newValue.first; phase = newValue.second }
    }

    /// Angle up from the horizontal in degrees, length and half-width, all
    /// at a 320pt card. Back to front.
    private static let primaries: [(Double, CGFloat, CGFloat)] = [
        (38, 96, 7), (48, 120, 7), (58, 138, 7.5), (68, 150, 7.5),
        (78, 154, 7.5), (88, 146, 7), (98, 128, 6.5),
    ]
    private static let coverts: [(Double, CGFloat, CGFloat)] = [
        (30, 64, 9), (41, 80, 9.5), (52, 92, 10), (63, 98, 10),
        (74, 96, 9.5), (85, 86, 9),
    ]
    private static let scapulars: [(Double, CGFloat, CGFloat)] = [
        (25, 40, 10), (40, 46, 11), (55, 48, 11), (70, 44, 10),
    ]

    var body: some View {
        Canvas { ctx, size in
            let u = cardWidth / 320
            let open = max(0, min(1, spread))
            // Folded, the wing is small and turned in behind the card; open,
            // it stands at full size. The beat only moves an open wing.
            let fold = (1 - open) * 42
            let stroke = Self.stroke(at: phase)
            let beat = stroke.angle * open
            let fan = 1 - (1 - stroke.fan) * open
            let scale = 0.35 + 0.65 * open
            let shoulder = CGPoint(x: size.width / 2, y: size.height / 2 - cardHeight * 0.12)

            for side in [-1.0, 1.0] {
                var wing = ctx
                wing.opacity = open
                wing.translateBy(x: shoulder.x + CGFloat(side) * cardWidth * 0.42, y: shoulder.y)
                wing.scaleBy(x: CGFloat(side), y: 1)
                wing.rotate(by: .degrees(-(fold + beat)))
                wing.scaleBy(x: scale * (0.92 + 0.08 * fan), y: scale)

                wing.drawLayer { glow in
                    glow.addFilter(.blur(radius: 9 * u))
                    draw(in: &glow, u: u, fan: fan, glow: true)
                }
                draw(in: &wing, u: u, fan: fan, glow: false)
            }
        }
        .allowsHitTesting(false)
    }

    /// Where the wing is in its beat: its angle above the rest pose, and how
    /// far its feathers are fanned (1 wide open, 0.75 drawn in). A fast
    /// downstroke from +20° to -24° over the first 40% of the beat, then a
    /// slower upstroke back with the feathers drawn in. Smoothstep at both
    /// ends, so the wing turns round rather than bouncing off either end.
    static func stroke(at phase: Double) -> (angle: Double, fan: Double) {
        let t = phase - phase.rounded(.down)
        let up = 20.0, down = -24.0
        func smooth(_ x: Double) -> Double { x * x * (3 - 2 * x) }
        if t < 0.4 {
            return (up + (down - up) * smooth(t / 0.4), 1)
        }
        let u = (t - 0.4) / 0.6
        return (down + (up - down) * smooth(u), 1 - 0.25 * sin(.pi * u))
    }

    private func draw(in ctx: inout GraphicsContext, u: CGFloat, fan: Double, glow: Bool) {
        for (row, feathers) in [Self.primaries, Self.coverts, Self.scapulars].enumerated() {
            for (angle, length, half) in feathers {
                var f = ctx
                // Drawn in about the middle of the fan on the upstroke.
                f.rotate(by: .degrees(-(60 + (angle - 60) * fan)))
                let path = feather(length: length * u, half: half * u)
                if glow {
                    f.fill(path, with: .color(.white.opacity(0.55)))
                    continue
                }
                // Front rows a touch brighter, so the layers read as layers.
                let base = 0.86 + 0.06 * Double(row)
                f.fill(path, with: .linearGradient(
                    Gradient(colors: [.white.opacity(base), .white.opacity(base - 0.2)]),
                    startPoint: .zero, endPoint: CGPoint(x: length * u, y: 0)))
                f.stroke(path, with: .color(Color(white: 0.55).opacity(0.55)), lineWidth: 0.7)
                var shaft = Path()
                shaft.move(to: CGPoint(x: 2 * u, y: 0))
                shaft.addLine(to: CGPoint(x: length * u * 0.82, y: 0))
                f.stroke(shaft, with: .color(Color(white: 0.6).opacity(0.5)), lineWidth: 0.6)
            }
        }
    }

    /// A pointed leaf from the shoulder along +x, a little fuller on the
    /// leading side, the way a flight feather is.
    private func feather(length: CGFloat, half: CGFloat) -> Path {
        var p = Path()
        p.move(to: .zero)
        p.addCurve(to: CGPoint(x: length, y: 0),
                   control1: CGPoint(x: length * 0.25, y: -half * 1.1),
                   control2: CGPoint(x: length * 0.78, y: -half * 0.9))
        p.addCurve(to: .zero,
                   control1: CGPoint(x: length * 0.78, y: half * 0.55),
                   control2: CGPoint(x: length * 0.25, y: half * 0.7))
        p.closeSubpath()
        return p
    }
}

/// Uncommon's flourish, on one progress: two card-shaped ripples leaving the
/// card's edges 0.15 apart in the first half, and ten specks of light rising
/// off its top edge across the whole run. Every piece is drawn only inside
/// its own window, so at 0 and at 1 the field draws nothing and can stay
/// mounted (§8.74). `Animatable`, so it moves every frame (§8.10).
fileprivate struct FlourishField: View, Animatable {
    var progress: Double
    let cardWidth: CGFloat
    let cardHeight: CGFloat
    let color: Color

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        Canvas { ctx, size in
            let centre = CGPoint(x: size.width / 2, y: size.height / 2)

            // Ripples: the card's own outline, growing and fading.
            for i in 0..<2 {
                let local = (progress - Double(i) * 0.15) / 0.45
                guard local > 0, local < 1 else { continue }
                let grow = CGFloat(1 - pow(1 - local, 2)) * 22
                let rect = CGRect(x: centre.x - cardWidth / 2 - grow,
                                  y: centre.y - cardHeight / 2 - grow,
                                  width: cardWidth + grow * 2,
                                  height: cardHeight + grow * 2)
                let path = Path(roundedRect: rect,
                                cornerRadius: WalletMetrics.cardRadius + grow,
                                style: .continuous)
                ctx.stroke(path, with: .color(color.opacity(0.8 * (1 - local))),
                           lineWidth: 2 - CGFloat(local))
            }

            // Specks: up off the top edge, each in its own window, swaying.
            for i in 0..<10 {
                let f = Double(i)
                let start = 0.05 + 0.045 * f
                let local = (progress - start) / 0.5
                guard local > 0, local < 1 else { continue }
                let across = (frac(f * 0.618_034) - 0.5) * 0.85
                let x = centre.x + CGFloat(across) * cardWidth
                    + CGFloat(sin(local * 5 + f) * 5)
                let y = centre.y - cardHeight / 2 - CGFloat(local) * (36 + 26 * CGFloat(frac(f * 0.414_214)))
                let r = (1.4 + 1.2 * frac(f * 0.732_051)) * (1 - 0.4 * local)
                let a = sin(.pi * local)
                ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                         with: .color(color.opacity(0.85 * a)))
            }
        }
        .allowsHitTesting(false)
    }

    private func frac(_ v: Double) -> Double { v - v.rounded(.down) }
}

/// Rare's glints: four-point stars that twinkle in and out one after another
/// round the card's edges, each turning a little as it grows and shrinks.
/// Placed by hand at the corners and along the edges, never by `hashValue`
/// (§8.35). `Animatable` over the progress, so each star has its moment
/// (§8.10).
fileprivate struct GlintField: View, Animatable {
    var progress: Double
    let cardWidth: CGFloat
    let cardHeight: CGFloat
    let color: Color

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    /// Where each star sits, in half-widths and half-heights from the
    /// card's centre, and how big it gets at its brightest.
    private static let stars: [(CGFloat, CGFloat, CGFloat)] = [
        (-1.04, -1.08, 11), (0.94, -0.86, 9), (1.1, 0.5, 12),
        (-1.08, 0.72, 9), (0.2, -1.22, 8), (-0.3, 1.18, 10),
    ]

    var body: some View {
        Canvas { ctx, size in
            let centre = CGPoint(x: size.width / 2, y: size.height / 2)
            for (i, star) in Self.stars.enumerated() {
                // Each star gets 0.4 of the run, starting 0.11 after the last.
                let local = (progress - Double(i) * 0.11) / 0.4
                guard local > 0, local < 1 else { continue }
                let s = sin(.pi * local)
                let r = star.2 * CGFloat(s)
                let p = CGPoint(x: centre.x + star.0 * cardWidth / 2,
                                y: centre.y + star.1 * cardHeight / 2)
                var g = ctx
                g.translateBy(x: p.x, y: p.y)
                g.rotate(by: .degrees(local * 90))
                let path = Self.sparkle(radius: r)
                g.fill(path, with: .color(color.opacity(0.9)))
                g.fill(Path(ellipseIn: CGRect(x: -r * 0.9, y: -r * 0.9, width: r * 1.8, height: r * 1.8)),
                       with: .radialGradient(Gradient(colors: [color.opacity(0.35 * s), .clear]),
                                             center: .zero, startRadius: 0, endRadius: r * 0.9))
            }
        }
        .allowsHitTesting(false)
    }

    /// A four-point star with concave sides, the shape a glint makes.
    private static func sparkle(radius r: CGFloat) -> Path {
        var p = Path()
        let waist = r * 0.18
        p.move(to: CGPoint(x: 0, y: -r))
        p.addQuadCurve(to: CGPoint(x: r, y: 0), control: CGPoint(x: waist, y: -waist))
        p.addQuadCurve(to: CGPoint(x: 0, y: r), control: CGPoint(x: waist, y: waist))
        p.addQuadCurve(to: CGPoint(x: -r, y: 0), control: CGPoint(x: -waist, y: waist))
        p.addQuadCurve(to: CGPoint(x: 0, y: -r), control: CGPoint(x: -waist, y: -waist))
        p.closeSubpath()
        return p
    }
}

/// The card's body in flight: it rises on each downstroke of `WingPair` and
/// sinks on the upstroke, with a slow sway, in step with the same beat. Lift
/// peaks as the downstroke ends and the low point is where the next begins.
/// Applied alike to the card, the wings and the halo, so they move as one.
/// `strength` is the wings' spread, so with the wings folded the card flies
/// level. `Animatable`, so it moves every frame of the beat (§8.10).
fileprivate struct FlightBob: ViewModifier, Animatable {
    var phase: Double
    var strength: Double

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(phase, strength) }
        set { phase = newValue.first; strength = newValue.second }
    }

    func body(content: Content) -> some View {
        let t = phase - phase.rounded(.down)
        // Low at the top of the wings, high at the bottom of the downstroke.
        let lift = t < 0.4 ? cos(.pi * t / 0.4) : -cos(.pi * (t - 0.4) / 0.6)
        let sway = sin(phase * .pi) * 1.5
        return content
            .offset(y: 6 * lift * strength)
            .rotationEffect(.degrees(sway * strength))
    }
}

/// Sparks thrown up off the pocket's lip as a card lands. One `Canvas`, and
/// `Animatable` so it is redrawn every frame of the throw (§8.10). The
/// scatter is arithmetic on the index, never `hashValue` (§8.35), so it is
/// the same throw every time.
fileprivate struct SparkBurst: View, Animatable {
    var progress: Double
    let count: Int
    let reach: CGFloat
    let spread: CGFloat
    let color: Color

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        Canvas { ctx, size in
            let origin = CGPoint(x: size.width / 2, y: size.height / 2)
            for i in 0..<count {
                let f = Double(i)
                // Up and out, never down into the pocket.
                let angle = Double.pi * (1.08 + 0.84 * frac(f * 0.618_034))
                let distance = Double(reach) * (0.45 + 0.55 * frac(f * 0.414_214 + 0.3)) * progress
                // Gravity pulls each spark down as it slows.
                let fall = 60 * progress * progress * frac(f * 0.732_051 + 0.1)
                let startX = (frac(f * 0.271_828) - 0.5) * Double(spread)
                let x = origin.x + startX + cos(angle) * distance
                let y = origin.y + sin(angle) * distance + fall
                let radius = (1.2 + 1.6 * frac(f * 0.577_215)) * (1 - 0.6 * progress)
                let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
                ctx.fill(Path(ellipseIn: rect), with: .color(color))
            }
        }
        .allowsHitTesting(false)
    }

    private func frac(_ v: Double) -> Double { v - v.rounded(.down) }
}

/// Motes drifting down through the Legendary beam, twinkling. `phase` runs
/// 0 to 1 over the whole descent and each mote wraps round the column, so
/// the field never runs dry. Transient, so a `Canvas` is affordable (§6).
fileprivate struct MoteField: View, Animatable {
    var phase: Double
    let width: CGFloat
    let height: CGFloat
    let spread: CGFloat

    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }

    var body: some View {
        Canvas { ctx, _ in
            let count = 34
            for i in 0..<count {
                let f = Double(i)
                let seedY = frac(f * 0.618_034)
                let speed = 0.35 + 0.5 * frac(f * 0.414_214)
                let t = frac(seedY + phase * speed)
                let y = Double(height) * t
                // The beam widens as it comes down, and so does the field.
                let halfWidth = Double(spread) * (0.25 + 0.75 * t) / 2
                let sway = sin((phase * 6 + f) * 1.3) * 6
                let x = Double(width) / 2 + (frac(f * 0.732_051) * 2 - 1) * halfWidth + sway
                let twinkle = 0.45 + 0.55 * abs(sin((phase * 9 + f * 0.7) * Double.pi))
                let radius = 0.8 + 1.4 * frac(f * 0.577_215)
                let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
                ctx.fill(Path(ellipseIn: rect), with: .color(.white.opacity(twinkle)))
            }
        }
        .frame(width: width, height: height)
        .allowsHitTesting(false)
    }

    private func frac(_ v: Double) -> Double { v - v.rounded(.down) }
}

// MARK: - Top spin

/// Vertical spin with mirrored back-face correction and sampled motion blur.
struct TopSpin: ViewModifier, Animatable {
    /// Current angle in degrees.
    var angle: Double
    /// Where the spin ends. Used to infer how fast it's currently turning.
    var total: Double
    /// Number of composited samples, including the leading face.
    var samples: Int = 7
    /// How far behind the leading face the smear reaches, at full speed.
    var smearArc: Double = 96
    /// False for a slow, deliberate turn. Speed is read from distance to go,
    /// which is right for a spin that decays and wrong for one that is slow
    /// all the way, like a Legendary card turning as it comes down.
    var blurs: Bool = true

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    /// The spin decays toward `total`, so distance-to-go is a good stand-in for
    /// angular velocity; no need to differentiate the timing curve.
    private var speed: Double {
        guard blurs, total > 0 else { return 0 }
        return min(1, max(0, total - angle) / 720)
    }

    func body(content: Content) -> some View {
        let speed = self.speed

        return ZStack {
            if speed > 0.02 {
                ForEach(1..<samples, id: \.self) { index in
                    let t = Double(index) / Double(samples - 1)
                    face(content, at: angle - t * smearArc * speed)
                        // Trailing samples fade out, so the smear reads as a
                        // wake behind the badge rather than N stacked copies.
                        .opacity(0.42 * speed * (1 - t))
                }
            }
            face(content, at: angle)
        }
        // Softens the discrete steps between samples into a continuous blur.
        .blur(radius: speed * 2.5)
    }

    @ViewBuilder
    private func face(_ content: Content, at faceAngle: Double) -> some View {
        let normalized = (faceAngle.truncatingRemainder(dividingBy: 360) + 360)
            .truncatingRemainder(dividingBy: 360)
        // Between 90° and 270° we're looking at the back of the badge, so
        // pre-mirror the artwork to cancel the reversal out.
        let showingBack = normalized > 90 && normalized < 270

        content
            .scaleEffect(x: showingBack ? -1 : 1, y: 1)
            .rotation3DEffect(.degrees(faceAngle),
                              axis: (x: 0, y: 1, z: 0),
                              perspective: 0.55)
    }
}

// MARK: - Hosting

/// What every host has to agree on about the queue. Kept outside the hosts
/// because each one mounts its own `CelebrationOverlay` with fresh state, so
/// on its own a new host could only start the event again from the top.
@MainActor
private enum CelebrationLedger {
    /// The event whose entrance has started on some host. A host that takes
    /// it over shows it landed, without the sound.
    static var started: String?
    /// The event the student has tapped away. The host that plays the exit
    /// releases it; a host that takes over meanwhile shows nothing.
    static var released: String?
    /// When each queued event was first seen, which is what tells a badge
    /// replayed from Progress (earned long before) from a new one.
    static var queuedAt: [String: Date] = [:]
    /// The full-screen layers on screen, oldest first.
    static var layers: [UUID] = []

    static func noteQueue(_ ids: [String]) {
        queuedAt = queuedAt.filter { ids.contains($0.key) }
        for id in ids where queuedAt[id] == nil { queuedAt[id] = Date() }
        // Whatever route an event left the queue by, it is finished with, so
        // the same id queued again later starts from the top.
        if let id = started, !ids.contains(id) { started = nil }
        if let id = released, !ids.contains(id) { released = nil }
    }

    static func finish(_ id: String) {
        if started == id { started = nil }
        if released == id { released = nil }
    }
}

/// Hosts celebrations on the highest active presentation layer.
struct CelebrationLayer: ViewModifier {
    @EnvironmentObject private var store: AppStore
    let isFullScreen: Bool
    /// This layer's place in `CelebrationLedger.layers`.
    @State private var token = UUID()

    /// Only the newest full-screen layer hosts, or the root when there is
    /// none. Every full-screen layer used to, so a results cover under its
    /// retry cover played one event twice, sound and haptics included, half
    /// of it where nobody could see. The ledger is not observable, but it
    /// only changes alongside `fullScreenLayers`, which re-renders every layer.
    private var hosts: Bool {
        isFullScreen ? CelebrationLedger.layers.last == token : store.fullScreenLayers == 0
    }

    func body(content: Content) -> some View {
        content
            .onAppear {
                CelebrationLedger.noteQueue(store.eventQueue.map(\.id))
                guard isFullScreen else { return }
                if !CelebrationLedger.layers.contains(token) { CelebrationLedger.layers.append(token) }
                store.fullScreenLayers += 1
            }
            .onDisappear {
                guard isFullScreen else { return }
                CelebrationLedger.layers.removeAll { $0 == token }
                store.fullScreenLayers = max(0, store.fullScreenLayers - 1)
            }
            .onChange(of: store.eventQueue.map(\.id)) { CelebrationLedger.noteQueue($0) }
            .overlay(alignment: .center) {
                if hosts, let event = store.eventQueue.first {
                    CelebrationOverlay(event: event, earnedDate: { unlockDate(of: event) }) {
                        CelebrationLedger.finish(event.id)
                        // Its own event only. A stow outlives its host, and by
                        // the time it ends the front of the queue may be one
                        // the student has not seen yet.
                        if store.eventQueue.first?.id == event.id { store.dismissCurrentEvent() }
                    }
                    // Distinct identity per event, so a queued follow-up gets a
                    // clean view rather than the previous one's leftover state.
                    .id(event.id)
                    .zIndex(10)
                }
            }
    }

    private func unlockDate(of event: AppEvent) -> Date? {
        guard case .achievement(let def) = event else { return nil }
        return store.achievements.statuses().first { $0.id == def.code }?.unlockedAt
    }
}

extension View {
    /// Marks this view as the host for celebration overlays. Pass
    /// `isFullScreen: true` from anything presented in a `fullScreenCover`.
    func celebrationLayer(isFullScreen: Bool = false) -> some View {
        modifier(CelebrationLayer(isFullScreen: isFullScreen))
    }
}
