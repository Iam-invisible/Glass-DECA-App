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
    @State private var sequence: Task<Void, Never>?
    /// The event id the current choreography belongs to. SwiftUI reuses this
    /// view when one queued event replaces another, which keeps every `@State`
    /// above, including `dismissing`, so `run()` must reset it.
    @State private var startedFor: String?

    // Putting an achievement away
    /// Where the badge sits at rest, in global space: where the card turns over.
    @State private var badgeCenter: CGPoint = .zero
    /// Nil until the student taps an achievement; then the card's progress
    /// from the badge into its pocket.
    @State private var stowStage: WalletStowScene.Stage?
    @State private var walletRise: CGFloat = 0
    @State private var walletSink: CGFloat = 0
    @State private var stowAdded = false
    /// False while the badge is still spinning and bouncing in. An
    /// achievement ignores taps until then, so the card never takes over a
    /// badge caught mid-flight.
    @State private var landed = false

    private let badgeSize: CGFloat = 132
    /// Fifteen turns. Kept in one place so the animation and the motion blur
    /// can't drift apart.
    private let totalSpin: Double = 15 * 360

    // MARK: - Content per event

    private var symbol: String {
        switch event {
        case .goalCompleted:        return "checkmark.circle.fill"
        case .freezeEarned:         return "snowflake"
        case .achievement(let def): return def.symbol
        }
    }

    private var tint: Color {
        switch event {
        case .goalCompleted:        return Palette.success
        case .freezeEarned:         return Palette.emphasis
        case .achievement(let def): return def.tier.tint
        }
    }

    private var eyebrow: String {
        switch event {
        case .goalCompleted: return "Daily goal"
        case .freezeEarned:  return "Reward earned"
        case .achievement(let def): return "\(def.tier.title) achievement"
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
                                origin: badgeCenter,
                                startWidth: badgeSize * 1.12,
                                stage: stage,
                                rise: walletRise,
                                sink: walletSink,
                                added: stowAdded)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { advance() }
        .onAppear(perform: run)
        .onChange(of: event.id) { _ in run() }
        .onDisappear { sequence?.cancel() }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits([.isModal, .isButton])
        .accessibilityLabel("\(eyebrow.capitalized). \(title). \(message)")
        .accessibilityHint("Double tap to continue")
        .accessibilityAction { advance() }
        .onPreferenceChange(BadgeCenterKey.self) { badgeCenter = $0 }
    }

    /// True when a tap puts the badge in the wallet rather than dismissing it.
    private var stows: Bool {
        guard case .achievement = event else { return false }
        return !reduceMotion && !voiceOver
    }

    private var background: some View {
        ZStack {
            // Keep the background opaque while the badge is on screen.
            Palette.canvas
            RadialGradient(colors: [tint.opacity(0.30 * glow), .clear],
                           center: .center,
                           startRadius: 8,
                           endRadius: 340)
        }
        .opacity(backdrop)
        .ignoresSafeArea()
    }

    private var badgeStack: some View {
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

            Text(stows ? "Tap to put it in your wallet" : "Tap anywhere to continue")
                .font(.appFootnote)
                .foregroundStyle(Palette.textTertiary)
                .opacity(hintShown ? 1 : 0)
                .padding(.bottom, 34)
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
        .shadow(color: tint.opacity(0.35 * glow), radius: 26, y: 10)
        .scaleEffect(scale)
    }

    private var badgeFace: some View {
        ZStack {
            RoundedRectangle(cornerRadius: badgeSize * 0.28, style: .continuous)
                .fill(isGold ? Palette.emphasisSoft : tint.opacity(0.16))

            RoundedRectangle(cornerRadius: badgeSize * 0.28, style: .continuous)
                .strokeBorder(tint.opacity(0.55), lineWidth: 2)

            Image(systemName: symbol)
                .font(.system(size: badgeSize * 0.42, weight: .semibold))
                .foregroundStyle(tint)

            // Use the adaptive ink colour for a visible shine in both themes.
            RoundedRectangle(cornerRadius: badgeSize * 0.28, style: .continuous)
                .fill(
                    LinearGradient(colors: [.clear,
                                            Color(lightHex: 0x000000, darkHex: 0xFFFFFF).opacity(0.18),
                                            .clear],
                                   startPoint: .topLeading,
                                   endPoint: .bottomTrailing)
                )
                .offset(x: shineX * badgeSize * 1.6)
                .allowsHitTesting(false)
        }
        .frame(width: badgeSize, height: badgeSize)
        .clipShape(RoundedRectangle(cornerRadius: badgeSize * 0.28, style: .continuous))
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
                .font(.appCaptionBold)
                .tracking(1.4)
                .foregroundStyle(tint)

            if case .achievement(let def) = event {
                TierPips(tier: def.tier, size: 7)
            }

            Text(title)
                .font(.appLargeTitle)
                .foregroundStyle(Palette.textPrimary)
                .multilineTextAlignment(.center)
                .axScale(0.7)
                .fixedSize(horizontal: false, vertical: true)

            Text(message)
                .font(.appCallout)
                .foregroundStyle(Palette.textSecondary)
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
            try? await sleep(0.32)
            withAnimation(.easeIn(duration: 0.16)) { offsetY = 0 }

            // Bounce 1; the heaviest hit
            try? await sleep(0.16)
            Haptics.impact(.heavy, intensity: 1.0)
            withAnimation(.easeOut(duration: 0.14)) { offsetY = -44 }
            try? await sleep(0.14)
            withAnimation(.easeIn(duration: 0.12)) { offsetY = 0 }

            // Bounce 2
            try? await sleep(0.12)
            Haptics.impact(.medium, intensity: 0.7)
            withAnimation(.easeOut(duration: 0.09)) { offsetY = -18 }
            try? await sleep(0.09)
            withAnimation(.easeIn(duration: 0.08)) { offsetY = 0 }

            // Bounce 3
            try? await sleep(0.08)
            Haptics.impact(.light, intensity: 0.5)
            withAnimation(.easeOut(duration: 0.06)) { offsetY = -6 }
            try? await sleep(0.06)
            withAnimation(.easeIn(duration: 0.05)) { offsetY = 0 }

            // Settle
            try? await sleep(0.05)
            Haptics.impact(.light, intensity: 0.3)
            landed = true

            // Present —––––––––––––––––––––––––––––––––––––––––––––––––––––
            try? await sleep(0.05)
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

            try? await sleep(0.18)
            withAnimation(.spring(response: 0.36, dampingFraction: 0.75)) { scale = 1.12 }
            withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) { textShown = true }

            // Shine + a final flourish for gold rewards
            try? await sleep(0.14)
            shineX = -1
            withAnimation(.easeInOut(duration: 0.7)) { shineX = 1 }
            if isGold {
                Haptics.impact(.heavy, intensity: 0.55)
            }

            try? await sleep(0.4)
            withAnimation(.easeIn(duration: 0.3)) { hintShown = true }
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
            landed = false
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
    /// continues.
    ///
    /// Not stored in `sequence`, which `onDisappear` cancels: once the student
    /// has tapped, the event has to be released even if the host changes
    /// mid-flight, as the plain dismissal's `asyncAfter` always was.
    private func stow() {
        guard !dismissing else { return }
        dismissing = true
        sequence?.cancel()
        SoundEffects.stop(.celebration)
        Haptics.tap()

        // Mounted at rest first: inserting the scene and animating it in the
        // same update would coalesce into one change with nothing to animate
        // from (§6).
        stowStage = .edgeOn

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

        Task { @MainActor in
            try? await sleep(0.03)
            withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { walletRise = 1 }

            try? await sleep(0.13)
            Haptics.impact(.light, intensity: 0.6)
            withAnimation(.spring(response: 0.42, dampingFraction: 0.72)) { stowStage = .faceUp }

            try? await sleep(0.44)
            withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) { stowStage = .overPocket }

            try? await sleep(0.38)
            withAnimation(.easeIn(duration: 0.2)) { stowStage = .tucked }

            // In: the wallet dips under the card and springs back.
            try? await sleep(0.2)
            Haptics.impact(.medium, intensity: 0.8)
            withAnimation(.easeOut(duration: 0.08)) { walletSink = 7 }
            withAnimation(.spring(response: 0.34, dampingFraction: 0.72)) { stowAdded = true }
            try? await sleep(0.08)
            withAnimation(.spring(response: 0.32, dampingFraction: 0.55)) { walletSink = 0 }

            try? await sleep(0.52)
            withAnimation(.easeIn(duration: 0.32)) {
                walletSink = 900
                backdrop = 0
            }

            try? await sleep(0.32)
            onDismiss()
        }
    }

    private func dismiss() {
        guard !dismissing else { return }
        dismissing = true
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

private struct BadgeCenterKey: PreferenceKey {
    static let defaultValue: CGPoint = .zero
    static func reduce(value: inout CGPoint, nextValue: () -> CGPoint) {
        value = nextValue()
    }
}

/// The wallet an achievement goes into when its celebration is tapped: the
/// same leather, pocket and bank card the profile's wallet draws, so the card
/// a student watches go in is the one they find there.
///
/// A pure renderer. `CelebrationOverlay` walks `stage` and the two offsets
/// through their beats, and every position here is computed from them, so an
/// animated change to any of them interpolates the geometry in between.
/// Layered leather, card, pocket front, so the card lies over the leather
/// while it hovers and slides *behind* the pocket's lip as it goes in.
fileprivate struct WalletStowScene: View {
    enum Stage { case edgeOn, faceUp, overPocket, tucked }

    let definition: AchievementDefinition
    /// The badge's centre in global space, where the card turns over.
    let origin: CGPoint
    /// The badge's width on screen, which the card starts at.
    let startWidth: CGFloat
    let stage: Stage
    /// 0 is wholly below the screen, 1 is up.
    let rise: CGFloat
    /// Carries the wallet and the card down together: the dip as the card
    /// lands, and the exit.
    let sink: CGFloat
    let added: Bool

    /// The leather above the card's top strip, which carries the title.
    private let header: CGFloat = 64
    /// The pocket's face below its lip, with its label, plus a margin.
    private let below: CGFloat = WalletMetrics.pocketFace + 24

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

            ZStack(alignment: .topLeading) {
                panel(width: width, height: visible + 160)
                    .offset(y: top + drop)

                BadgeCardFace(status: AchievementStatus(definition: definition, unlockedAt: Date()),
                              width: cardWidth)
                    .shadow(color: Color.black.opacity(0.35), radius: 8, x: 0, y: 3)
                    .rotation3DEffect(.degrees(stage == .edgeOn ? -90 : 0),
                                      axis: (x: 0, y: 1, z: 0),
                                      perspective: 0.55)
                    .scaleEffect(stage == .edgeOn ? min(1, startWidth / cardWidth) : 1)
                    .position(cardCenter(frame: frame, width: width,
                                         tuckedY: tuckedY, cardHeight: cardHeight))
                    .offset(y: sink)

                // Long enough to run past the bottom of any phone.
                WalletPocketFront(label: definition.tier.title,
                                  height: cardHeight - peek + WalletMetrics.pocketFace + 160)
                    .frame(width: max(0, width - 2 * Metrics.gutter))
                    .offset(x: Metrics.gutter, y: top + header + peek + drop)
            }
        }
    }

    private func cardCenter(frame: CGRect, width: CGFloat,
                            tuckedY: CGFloat, cardHeight: CGFloat) -> CGPoint {
        switch stage {
        case .edgeOn, .faceUp:
            return CGPoint(x: origin.x - frame.minX, y: origin.y - frame.minY)
        case .overPocket:
            // Clear of the lip, so the drop goes in rather than across.
            return CGPoint(x: width / 2,
                           y: tuckedY - (cardHeight - WalletMetrics.cardPeek) - 16)
        case .tucked:
            return CGPoint(x: width / 2, y: tuckedY)
        }
    }

    private func panel(width: CGFloat, height: CGFloat) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Wallet")
                .font(.appTitle)
            Spacer(minLength: 8)
            if added {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .decorative()
                    Text("Added")
                        .font(.appFootnote.weight(.semibold))
                }
                .transition(.opacity.combined(with: .scale(scale: 0.8)))
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .foregroundStyle(WalletInk.text)
        .padding(.horizontal, Metrics.gutter + 6)
        .padding(.top, 20)
        .frame(width: width, height: height, alignment: .top)
        .background(
            WalletLeather()
                .overlay {
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .inset(by: 9)
                        .stroke(WalletInk.stitch,
                                style: StrokeStyle(lineWidth: 1.2, lineCap: .round, dash: [5, 4]))
                }
                .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
                .shadow(color: Color.black.opacity(0.35), radius: 24, y: -4)
        )
    }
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

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    /// The spin decays toward `total`, so distance-to-go is a good stand-in for
    /// angular velocity; no need to differentiate the timing curve.
    private var speed: Double {
        guard total > 0 else { return 0 }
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

/// Hosts celebrations on the highest active presentation layer.
struct CelebrationLayer: ViewModifier {
    @EnvironmentObject private var store: AppStore
    let isFullScreen: Bool

    private var hosts: Bool {
        isFullScreen ? true : store.fullScreenLayers == 0
    }

    func body(content: Content) -> some View {
        content
            .onAppear { if isFullScreen { store.fullScreenLayers += 1 } }
            .onDisappear { if isFullScreen { store.fullScreenLayers = max(0, store.fullScreenLayers - 1) } }
            .overlay(alignment: .center) {
                if hosts, let event = store.eventQueue.first {
                    CelebrationOverlay(event: event) {
                        store.dismissCurrentEvent()
                    }
                    // Distinct identity per event, so a queued follow-up gets a
                    // clean view rather than the previous one's leftover state.
                    .id(event.id)
                    .zIndex(10)
                }
            }
    }
}

extension View {
    /// Marks this view as the host for celebration overlays. Pass
    /// `isFullScreen: true` from anything presented in a `fullScreenCover`.
    func celebrationLayer(isFullScreen: Bool = false) -> some View {
        modifier(CelebrationLayer(isFullScreen: isFullScreen))
    }
}
