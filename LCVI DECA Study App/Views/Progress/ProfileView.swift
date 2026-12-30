//
//  ProfileView.swift
//  LCVI DECA Study App
//
//  The wallet: the badges a student has earned, as a deck of cards on the
//  blue, and their study pass. Any card can be picked up, tilted and turned over.
//
//  Every figure comes from `AppStore.profileSummary()`, which only reads what
//  an install already stores, so an existing student's pass shows their whole
//  history the first time it opens.
//

import SwiftUI

// MARK: - Overlay

/// Opened from Progress and drawn at the app root, so it covers the tab bar.
/// One card is in the hand at a time (`focus`), or none.
struct ProfileOverlay: View {
    let onClose: () -> Void

    @EnvironmentObject private var store: AppStore
    @Environment(\.glassReduceMotion) private var reduceMotion

    @State private var summary = ProfileSummary()
    /// Rarest first, then newest.
    @State private var earned: [AchievementStatus] = []
    /// Where in `earned` the top of the deck is.
    @State private var top = 0
    @State private var focus: WalletItem?
    @State private var overBlue = true
    /// Bumped by the Turn over button, which the card in the hand turns on.
    @State private var turnRequest = 0
    @Namespace private var cards

    private var move: Animation? {
        reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.82)
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Palette.canvas.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: Metrics.tileGap) {
                        hero(width: geo.size.width)
                        Group {
                            PlainList(rows: rows)
                            if !earned.isEmpty { tiers }
                        }
                        .padding(.horizontal, Metrics.tileGap)
                    }
                    .padding(.bottom, 24)
                }
                .onPreferenceChange(HeroUnderStatusKey.self) { overBlue = $0 }
                .overlay(alignment: .top) {
                    HStack {
                        RoundButton(symbol: "xmark", label: "Close",
                                    ink: overBlue ? .white : Palette.textPrimary,
                                    fill: overBlue ? .white.opacity(0.16) : Palette.card) { close() }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 6)
                }
                .accessibilityHidden(focus != nil)

                if focus != nil {
                    // Solid, so the deck's own words do not show through
                    // under the card and its hint.
                    HeroBackground(fullPage: true)
                        .ignoresSafeArea()
                        .onTapGesture { putBack() }
                        .transition(.opacity)
                }

                if let focus {
                    inHand(focus, width: geo.size.width)
                        .padding(.horizontal, Metrics.gutter)
                        .zIndex(2)
                }
            }
        }
        .onAppear {
            summary = store.profileSummary()
            earned = store.achievements.statuses()
                .filter(\.isUnlocked)
                .sorted {
                    $0.definition.tier != $1.definition.tier
                        ? $0.definition.tier > $1.definition.tier
                        : ($0.unlockedAt ?? .distantPast) > ($1.unlockedAt ?? .distantPast)
                }
        }
        .statusInk(overBlue: overBlue || focus != nil)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private var rows: [PlainRow] {
        [
            PlainRow(title: "Study pass", value: "No. \(summary.ticketNumber)", symbol: "ticket") {
                withAnimation(move) { focus = .ticket }
            },
            // Coins are spent in the Shop, so that is where the row goes.
            PlainRow(title: "Coins", value: store.settings.coins.formatted(), symbol: "circle.hexagongrid") {
                close { store.openShop() }
            }
        ]
    }

    // MARK: The deck

    private func hero(width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HeroLabel("Badges earned")
                TwoTone.hero("\(earned.count)", "/\(summary.achievementsTotal)", size: 84)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(earned.count) of \(summary.achievementsTotal) badges earned")

            if !earned.isEmpty {
                deck(cardWidth: max(0, width - 48))
                    .padding(.top, 18)
            }

            Text(hint)
                .font(.appCallout)
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 16)
                .accessibilityHidden(!earned.isEmpty)
        }
        .padding(.horizontal, 24)
        .padding(.top, pinnedBarHeight)
        .blueHero(bottom: 26)
    }

    /// How many of each tier are in the wallet, rarest first.
    private var tiers: some View {
        let all = AchievementService.definitions
        return PageSection(title: "By tier") {
            ForEach(Array(AchievementTier.allCases.reversed().enumerated()), id: \.element) { index, tier in
                let total = all.filter { $0.tier == tier }.count
                let count = earned.filter { $0.definition.tier == tier }.count
                if index > 0 { RowLine() }
                HStack(spacing: 12) {
                    Text(tier.title)
                        .font(.appBodyMedium)
                        .foregroundStyle(Palette.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    TwoTone(value: "\(count)", unit: "/\(total)", size: 20)
                }
                .padding(.vertical, 14)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(tier.title), \(count) of \(total)")
            }
        }
    }

    private var hint: String {
        switch earned.count {
        case 0:  return "Badges you earn are kept here as cards."
        case 1:  return "Tap the card to pick it up."
        default: return "Tap the card to pick it up. Swipe for the next one."
        }
    }

    /// The top card and the edges of up to two behind it.
    private func deck(cardWidth: CGFloat) -> some View {
        let shown = min(3, earned.count)
        let step: CGFloat = 12
        let deckCards = (0..<shown).map { (depth: $0, status: earned[(top + $0) % earned.count]) }
        return ZStack(alignment: .top) {
            ForEach(deckCards, id: \.status.id) { card in
                let item = WalletItem.achievement(card.status.definition.code)
                Group {
                    if focus == item {
                        Color.clear.frame(width: cardWidth, height: cardWidth / WalletMetrics.cardAspect)
                    } else {
                        BadgeCardFace(status: card.status, width: cardWidth)
                            .shadow(color: .black.opacity(0.3), radius: 8, y: -2)
                            .matchedGeometryEffect(id: item, in: cards, properties: .position)
                    }
                }
                .scaleEffect(1 - 0.06 * CGFloat(card.depth), anchor: .top)
                .offset(y: step * CGFloat(shown - 1 - card.depth))
                .zIndex(-Double(card.depth))
                .transition(card.depth == 0
                            ? .move(edge: .leading).combined(with: .opacity) : .opacity)
                .accessibilityHidden(card.depth > 0)
            }
        }
        .padding(.bottom, step * CGFloat(shown - 1))
        .contentShape(Rectangle())
        .onTapGesture { pickUp() }
        // Beside the scroll view's drag, and only for a sideways flick.
        .simultaneousGesture(
            DragGesture(minimumDistance: 16)
                .onEnded { drag in
                    let x = drag.translation.width
                    guard abs(x) > 30, abs(x) > abs(drag.translation.height) else { return }
                    turnDeck(by: x < 0 ? 1 : -1)
                }
        )
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Picks the card up")
        .accessibilityAction { pickUp() }
        .accessibilityAction(named: "Next card") { turnDeck(by: 1) }
        .accessibilityAction(named: "Previous card") { turnDeck(by: -1) }
    }

    private func pickUp() {
        guard earned.indices.contains(top) else { return }
        Haptics.tap()
        withAnimation(move) { focus = .achievement(earned[top].definition.code) }
    }

    private func turnDeck(by step: Int) {
        guard earned.count > 1 else { return }
        Haptics.tap()
        withAnimation(move) { top = (top + step + earned.count) % earned.count }
    }

    // MARK: The card in the hand

    /// Fits on screen at every size up to the top of the standard range, so
    /// it never scrolls there. At the accessibility sizes nothing is measured
    /// (§5b), so it scrolls, and the card's gestures stand down so the scroll
    /// works; buttons do their jobs instead, beside VoiceOver's actions.
    private func inHand(_ item: WalletItem, width: CGFloat) -> some View {
        AXGate { isAX in
            if isAX {
                ScrollView { column(item, interactive: false, width: width).padding(.vertical, 12) }
            } else {
                column(item, interactive: true, width: width)
                    .frame(maxHeight: .infinity)
            }
        }
    }

    private func column(_ item: WalletItem, interactive: Bool, width: CGFloat) -> some View {
        VStack(spacing: Metrics.stackSpacing) {
            card(item, interactive: interactive, width: width)
                .matchedGeometryEffect(id: item, in: cards, properties: .position)
                .transition(item == .ticket
                            ? .move(edge: .bottom).combined(with: .opacity) : .opacity)

            if interactive {
                Text("Swipe sideways to turn it over. Swipe down to put it back.")
                    .font(.appFootnote)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)
            } else {
                // The swipes are off here, so the hint would be wrong and the
                // back of the card out of reach without these.
                softButton("Turn over", systemImage: "arrow.left.arrow.right") { turnRequest += 1 }
                softButton("Put back", systemImage: "arrow.down") { putBack() }
            }
        }
    }

    private func softButton(_ title: String, systemImage: String,
                            action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Label(title, systemImage: systemImage)
                .font(.appHeadline)
                .foregroundStyle(Palette.accent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(Capsule().fill(Palette.accentSoft))
        }
        .buttonStyle(PressableButtonStyle(haptic: false))
    }

    @ViewBuilder
    private func card(_ item: WalletItem, interactive: Bool, width: CGFloat) -> some View {
        switch item {
        case .ticket:
            // `earned` is rarest first, so this stamps the ticket with the
            // hardest badge the student holds.
            ProfileTicket(summary: summary,
                          stamp: earned.first,
                          interactive: interactive,
                          turnRequest: turnRequest,
                          onSwipeDown: putBack,
                          swipeDownLabel: "Put back in wallet")
        case .achievement(let code):
            if let status = earned.first(where: { $0.definition.code == code }) {
                AchievementPassCard(status: status,
                                    width: WalletMetrics.cardWidth(in: width),
                                    interactive: interactive,
                                    turnRequest: turnRequest,
                                    onSwipeDown: putBack)
            }
        }
    }

    // MARK: Moves

    private func putBack() {
        withAnimation(move) { focus = nil }
    }

    private func close(then after: (() -> Void)? = nil) {
        onClose()
        after?()
    }
}

// MARK: - The ticket

/// The profile as a ticket stub, both sides.
///
/// **Front**: the event on an accent band, the lifetime Questions / Correct /
/// Accuracy row, and a stub with the barcode. **Back**: the detailed record,
/// which is what lets the front be short enough to fit an iPhone 8 without
/// scrolling. Both sides carry the perforation at the same height, because it
/// is one cut through one card.
struct ProfileTicket: View {
    let summary: ProfileSummary
    /// The badge stamped on the stub. Nil before the first one is earned,
    /// when the stub shows where it will go.
    var stamp: AchievementStatus? = nil
    var interactive: Bool = true
    /// Turns the ticket over each time it changes (`HandheldCard`).
    var turnRequest: Int = 0
    var onSwipeDown: () -> Void
    var swipeDownLabel: String

    @Environment(\.glassReduceMotion) private var reduceMotion
    /// 0 shows accuracy, 180 shows the wrong count.
    @State private var flip: Double = 0
    /// The taller of the two sides' upper sections. Both are drawn at it so
    /// the perforation, and the notches cut at it, line up on both faces.
    @State private var upper: CGFloat = 0
    /// False until the stamp has come down onto the stub.
    @State private var stamped = false

    private let notch: CGFloat = 12

    private var shape: TicketShape {
        TicketShape(notchY: upper + 0.75, notchRadius: notch, cornerRadius: Metrics.cardRadius)
    }

    var body: some View {
        HandheldCard(shape: AnyShape(shape),
                     interactive: interactive,
                     onSwipeDown: onSwipeDown,
                     swipeDownLabel: swipeDownLabel,
                     // The header is page ink on the accent, which a full
                     // gloss washes under 4.5 on the lighter warm themes.
                     gloss: GlossLight.peaks(keeping: Palette.canvas,
                                             readableOn: Palette.accent),
                     turnRequest: turnRequest) {
            side(upper: frontUpper, lower: frontStub)
        } back: {
            side(upper: backUpper, lower: backStub)
        }
        .onPreferenceChange(UpperKey.self) { upper = $0 }
        .onAppear(perform: stampDown)
        // The overlay reads the badges in its own `onAppear`, so the first
        // time Profile opens the ticket appears before its stamp does.
        .onChange(of: stamp?.id) { _ in stampDown() }
    }

    /// The stamp comes down once the ticket has printed up from the bottom:
    /// it drops from above the stub, lands with a knock, and settles. Only a
    /// real badge knocks; the empty outline just appears, and does not read
    /// `stamped`, so nothing is latched until there is a badge to drop.
    private func stampDown() {
        guard !stamped, stamp != nil else { return }
        guard !reduceMotion else {
            stamped = true
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
            guard !stamped else { return }
            withAnimation(Motion.pop) { stamped = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.11) {
                Haptics.impact(.medium, intensity: 0.9)
            }
        }
    }

    private func side<U: View, L: View>(upper top: U, lower: L) -> some View {
        VStack(spacing: 0) {
            top
                .background(GeometryReader { geo in
                    Color.clear.preference(key: UpperKey.self, value: geo.size.height)
                })
                .frame(minHeight: upper, alignment: .top)
            perforationLine
            lower
        }
    }

    // MARK: Front

    private var frontUpper: some View {
        VStack(spacing: 0) {
            header
            figures
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, summary.habitLine == nil ? 16 : 10)
            if let habit = summary.habitLine {
                Text(habit)
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 14)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text("GLASS · STUDY PASS")
                    .font(.appCaptionBold)
                    .tracking(1.4)
                Spacer(minLength: 8)
                Text("No. \(summary.ticketNumber)")
                    .font(.numeric(15, weight: .bold))
            }
            Text(summary.trackCode)
                .font(.appDisplay(38))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(summary.eventName ?? summary.trackTitle)
                .font(.appFootnote)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        // Page ink on a filled accent, which every theme is measured to clear.
        .foregroundStyle(Palette.canvas)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .padding(.bottom, 14)
        .background(TicketBand(symbol: summary.trackSymbol, seed: summary.barcodeSeed))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Study pass number \(summary.ticketNumber). \(summary.eventName ?? summary.trackTitle)")
    }

    private var figures: some View {
        AdaptiveStack(horizontalSpacing: 0, verticalSpacing: 12) {
            figure(label: "Questions", value: summary.answered.formatted())
            divider
            figure(label: "Correct", value: summary.correct.formatted())
            divider
            accuracyCell
        }
    }

    private var divider: some View {
        AXGate { isAX in
            if !isAX {
                Rectangle().fill(Palette.stroke).frame(width: 1, height: 36)
            }
        }
    }

    private func figure(label: String, value: String, symbol: String? = nil) -> some View {
        VStack(spacing: 3) {
            HStack(spacing: 4) {
                Text(label)
                    .font(.appFootnote)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 10, weight: .semibold))
                        .decorative()
                }
            }
            .foregroundStyle(Palette.textSecondary)
            Text(value)
                .font(.numeric(22, weight: .bold))
                .foregroundStyle(Palette.textPrimary)
                .lineLimit(1)
                .axScale(0.6)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    /// Accuracy, which turns over to the wrong count when tapped. The wrong
    /// count is never on the ticket unless the student asks for it.
    private var accuracyCell: some View {
        let showingWrong = flip > 90
        return Button {
            Haptics.tap()
            withAnimation(reduceMotion ? nil : Motion.snappy) {
                flip = showingWrong ? 0 : 180
            }
        } label: {
            ZStack {
                figure(label: "Accuracy", value: "\(Int((summary.accuracy * 100).rounded()))%",
                       symbol: "eye")
                    .modifier(FlipFace(angle: flip, isBack: false))
                figure(label: "Wrong", value: summary.wrong.formatted(), symbol: "eye.slash")
                    .modifier(FlipFace(angle: flip, isBack: true))
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(showingWrong
            ? "\(summary.wrong) wrong"
            : "Accuracy, \(Int((summary.accuracy * 100).rounded())) percent")
        .accessibilityHint(showingWrong ? "Double tap to show accuracy"
                                        : "Double tap to show how many were wrong")
        .accessibilityAddTraits(.isButton)
    }

    /// The barcode and the join date on the left, the stamp on the right. The
    /// number is not repeated here: the band already carries it.
    private var frontStub: some View {
        // Side by side up to the top of the measured range; stacked at the
        // accessibility sizes, where the stamp's text needs the width (§5b).
        AdaptiveStack(horizontalSpacing: 14, verticalSpacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                TicketBarcode(seed: summary.barcodeSeed)
                    .frame(height: 28)
                    .decorative()
                Text("Joined \(summary.joinedOn.formatted(.dateTime.day().month(.abbreviated).year()))")
                    .font(.appCaption)
                    .foregroundStyle(Palette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .accessibilityElement(children: .combine)

            Group {
                if let stamp {
                    TicketStamp(status: stamp)
                        .scaleEffect(stamped ? 1 : 1.7)
                        .opacity(stamped ? 1 : 0)
                } else {
                    TicketStampSlot()
                }
            }
            .rotationEffect(.degrees(-8))
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }

    // MARK: Back

    private var backUpper: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("STUDY RECORD")
                .font(.appCaptionBold)
                .tracking(1.4)
                .foregroundStyle(Palette.textSecondary)
            AXGate { isAX in
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .topLeading),
                                         count: isAX ? 2 : 4),
                          alignment: .leading, spacing: 14) {
                    cell("Day streak", summary.currentStreak.formatted())
                    cell("Best streak", summary.longestStreak.formatted())
                    cell("Days studied", summary.daysStudied.formatted())
                    cell("Time studied", timeStudied)
                    cell("Cluster exams", summary.examCount.formatted())
                    cell("Best exam", summary.bestExamScore.map { "\(Int($0.rounded()))%" } ?? "None")
                    cell("Mistakes fixed", summary.mistakesFixed.formatted())
                    cell("Still open", summary.mistakesOpen.formatted())
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
    }

    private var backStub: some View {
        HStack(alignment: .top, spacing: 8) {
            cell("Achievements", "\(summary.achievementsUnlocked) of \(summary.achievementsTotal)")
            cell("Roleplays", summary.roleplays.formatted())
            cell("Quick Thinks", summary.quickThinks.formatted())
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }

    private func cell(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.appCaption)
                .foregroundStyle(Palette.textSecondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Text(value)
                .font(.numeric(17, weight: .semibold))
                .foregroundStyle(Palette.textPrimary)
                .lineLimit(1)
                .axScale(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var timeStudied: String {
        let minutes = Int(summary.secondsStudied / 60)
        guard minutes >= 60 else { return "\(minutes)m" }
        return "\((minutes / 60).formatted())h \(minutes % 60)m"
    }

    private var perforationLine: some View {
        Line()
            .stroke(Palette.textSecondary.opacity(0.45),
                    style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [0.1, 6]))
            .frame(height: 1.5)
            .padding(.horizontal, notch + 8)
            .decorative()
    }
}

// MARK: - Band

/// The ticket's accent band, engraved the way a printed ticket is. Fine wave
/// lines run across it, seeded per install like the barcode, so no two
/// tickets carry the same pattern, and the track's glyph is cut in large at
/// the bottom-right, bled off the edge.
///
/// **Both are drawn in `textPrimary`, the opposite ink to the band's text,**
/// and that is measured rather than taste. The text is page ink, and art in
/// page ink sits between the text and the band, so it can only take contrast
/// away: at the gloss's peak in light mode it took the text from 4.82 to 3.97.
/// Art in the other ink pushes the band away from the text instead. Measured
/// on the default theme, the text over the glyph goes 7.81 → 9.13 in light
/// (5.45 at the gloss peak) and 7.59 → 8.62 in dark, and the glyph still sits
/// 1.17 / 1.14 off the band, which is enough to see and not enough to read as
/// a second colour. It holds for every theme, because `textPrimary` is always
/// the far side of the accent from page ink.
///
/// The art is laid on as overlays of the fill, never beside it in a stack, so
/// a 120pt glyph cannot widen the band (§8.71).
struct TicketBand: View {
    let symbol: String
    let seed: UInt64

    var body: some View {
        Palette.accent
            .overlay {
                Canvas { ctx, size in
                    var rng = SplitMix64(seed: seed ^ 0x6775_696C_6C6F)
                    let lines = 7
                    let amplitude = size.height * 0.16
                    let wavelength = size.width * (0.55 + Double(rng.next() % 100) / 400)
                    let drift = Double(rng.next() % 628) / 100
                    for index in 0..<lines {
                        let base = size.height * (CGFloat(index) + 0.5) / CGFloat(lines)
                        let phase = drift + Double(index) * 0.55
                        var path = Path()
                        var x: CGFloat = 0
                        path.move(to: CGPoint(x: 0, y: base + amplitude * sin(phase)))
                        while x <= size.width {
                            x += 3
                            let y = base + amplitude * sin(2 * .pi * Double(x) / wavelength + phase)
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                        ctx.stroke(path, with: .color(Palette.textPrimary.opacity(0.10)), lineWidth: 0.6)
                    }
                }
            }
            .overlay(alignment: .bottomTrailing) {
                Image(systemName: symbol)
                    .font(.system(size: 118, weight: .regular))
                    .foregroundStyle(Palette.textPrimary.opacity(0.14))
                    .rotationEffect(.degrees(-12))
                    .offset(x: 28, y: 34)
            }
            .clipped()
            .accessibilityHidden(true)
    }
}

// MARK: - Stamp

/// The student's rarest badge, stamped onto the stub. A double-ruled frame
/// with the badge's glyph, name and tier, in the accent, which clears 4.5 on a
/// card in every theme (§5a). It is ink on paper, so it is flat: no fill, no
/// shadow, no light.
struct TicketStamp: View {
    let status: AchievementStatus

    private var def: AchievementDefinition { status.definition }

    var body: some View {
        VStack(spacing: 3) {
            Image(systemName: def.symbol)
                .font(.system(size: 16, weight: .semibold))
                .decorative()
            Text(def.title.uppercased())
                .font(.appCaptionBold)
                .tracking(0.8)
                .multilineTextAlignment(.center)
                .axLineLimit(2)
                .axScale(0.75)
                .fixedSize(horizontal: false, vertical: true)
            Text(def.tier.title.uppercased())
                .font(.system(size: 9, weight: .bold))
                .tracking(1.6)
        }
        .foregroundStyle(Palette.accent)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        // Fixed beside the barcode; the full width of the stub once the stub
        // stacks at the accessibility sizes.
        .modifier(StampWidth())
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Palette.accent, lineWidth: 1.6)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(Palette.accent.opacity(0.6), lineWidth: 0.7)
                .padding(3)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Stamped with your rarest badge: \(def.title), \(def.tier.title)")
    }
}

private struct StampWidth: ViewModifier {
    @Environment(\.dynamicTypeSize) private var size

    func body(content: Content) -> some View {
        content.frame(width: size.isAccessibilitySize ? nil : 112)
    }
}

/// Where the stamp will go, before there is a badge to put there.
struct TicketStampSlot: View {
    var body: some View {
        AXGate { isAX in
            Text("Your first badge is stamped here")
                .font(.appCaption)
                .foregroundStyle(Palette.textSecondary)
                .multilineTextAlignment(.center)
                // Shrinks into the fixed box beside the barcode up to the top
                // of the standard range. At the accessibility sizes the box
                // takes the stub's width and grows with the text, as the
                // stamp does, instead of truncating it.
                .lineLimit(isAX ? nil : 3)
                .minimumScaleFactor(isAX ? 1 : 0.8)
                .fixedSize(horizontal: false, vertical: isAX)
                .padding(10)
                .modifier(StampWidth())
                .relaxedFrame(height: 64)
        }
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Palette.textSecondary.opacity(0.6),
                              style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
        )
    }
}

// MARK: - Pieces

private struct UpperKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// One face of the accuracy cell turning over. `Animatable`, so the face
/// hides at the exact frame it turns edge-on instead of cross-fading with a
/// mirrored copy of the other side (§8.10).
private struct FlipFace: ViewModifier, Animatable {
    var angle: Double
    let isBack: Bool

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    func body(content: Content) -> some View {
        let backShowing = angle > 90
        content
            .opacity(backShowing == isBack ? 1 : 0)
            .rotation3DEffect(.degrees(isBack ? angle - 180 : angle),
                              axis: (x: 0, y: 1, z: 0), perspective: 0.4)
    }
}

/// A horizontal line through the middle of its frame, for the perforation.
private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return p
    }
}

/// A rounded rectangle with a half-circle bitten out of each side at
/// `notchY`, which is what makes a card read as a ticket.
struct TicketShape: Shape {
    var notchY: CGFloat
    var notchRadius: CGFloat = 12
    var cornerRadius: CGFloat = 24

    func path(in rect: CGRect) -> Path {
        let r = min(cornerRadius, rect.width / 2, rect.height / 2)
        let n = notchRadius
        var p = Path()
        // Without a measurement yet, or with no room for a notch, draw a plain
        // card rather than a notch through a corner.
        guard notchY > r + n, notchY < rect.height - r - n else {
            p.addRoundedRect(in: rect, cornerSize: CGSize(width: r, height: r), style: .continuous)
            return p
        }
        let y = rect.minY + notchY

        p.move(to: CGPoint(x: rect.minX + r, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        p.addArc(center: CGPoint(x: rect.maxX - r, y: rect.minY + r), radius: r,
                 startAngle: .degrees(-90), endAngle: .degrees(0), clockwise: false)
        p.addLine(to: CGPoint(x: rect.maxX, y: y - n))
        p.addArc(center: CGPoint(x: rect.maxX, y: y), radius: n,
                 startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: true)
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
        p.addArc(center: CGPoint(x: rect.maxX - r, y: rect.maxY - r), radius: r,
                 startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        p.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
        p.addArc(center: CGPoint(x: rect.minX + r, y: rect.maxY - r), radius: r,
                 startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        p.addLine(to: CGPoint(x: rect.minX, y: y + n))
        p.addArc(center: CGPoint(x: rect.minX, y: y), radius: n,
                 startAngle: .degrees(90), endAngle: .degrees(-90), clockwise: true)
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        p.addArc(center: CGPoint(x: rect.minX + r, y: rect.minY + r), radius: r,
                 startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        p.closeSubpath()
        return p
    }
}

/// Decorative bars, seeded per install so a student's stub is the same every
/// time it opens. `SplitMix64`, not `hashValue` (§8.35).
struct TicketBarcode: View {
    let seed: UInt64

    var body: some View {
        Canvas { ctx, size in
            var rng = SplitMix64(seed: seed &* 0x9E37_79B9_7F4A_7C15)
            var x: CGFloat = 0
            while x < size.width {
                let bar = CGFloat(rng.next() % 3 + 1)
                let gap = CGFloat(rng.next() % 2 + 1) * 1.5
                guard x + bar <= size.width else { break }
                ctx.fill(Path(CGRect(x: x, y: 0, width: bar, height: size.height)),
                         with: .color(Palette.textPrimary))
                x += bar + gap
            }
        }
    }
}
