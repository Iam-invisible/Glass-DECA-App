//
//  ProfileView.swift
//  LCVI DECA Study App
//
//  The student's profile, shown over the app as a ticket they can hold: it
//  leans under a fixed light, spins over on a sideways swipe to show the
//  detailed record on its back, and goes into a wallet on a swipe down.
//
//  Every figure comes from `AppStore.profileSummary()`, which only reads what
//  an install already stores, so an existing student's ticket shows their
//  whole history the first time it opens.
//

import SwiftUI

// MARK: - Overlay

/// Opened from Progress's Profile pill and drawn at the app root, so it sits
/// over the tab bar the way the coin guide does.
///
/// One card is in the hand at a time (`focus`). With the wallet shut that is
/// always the ticket; with it open, it is whichever pass was pulled out, or
/// none. Moving between the hand and the wallet is a matched-geometry move, so
/// a card travels into its slot rather than disappearing from one place and
/// appearing in another.
struct ProfileOverlay: View {
    let onClose: () -> Void

    @EnvironmentObject private var store: AppStore
    @Environment(\.glassReduceMotion) private var reduceMotion
    @Environment(\.glassReduceTransparency) private var reduceTransparency

    @State private var summary = ProfileSummary()
    @State private var earned: [AchievementStatus] = []
    @State private var shown = false
    @State private var walletOpen = false
    @State private var focus: WalletItem? = .ticket
    /// The pocket fanned open, if any. One at a time, as with a real wallet.
    @State private var openPocket: String?
    /// Bumped by the Turn over button, which the card in the hand turns on.
    @State private var turnRequest = 0
    @Namespace private var cards

    private var move: Animation? {
        reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.82)
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                scrim

                if walletOpen {
                    wallet(height: geo.size.height * 0.84, width: geo.size.width)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .transition(.opacity)
                }

                if walletOpen && focus != nil {
                    // Dims the wallet behind a pass that has been pulled out.
                    Palette.shadow.opacity(0.35)
                        .ignoresSafeArea()
                        .onTapGesture { putBack() }
                        .transition(.opacity)
                        .accessibilityHidden(true)
                }

                if let focus {
                    inHand(focus, width: geo.size.width)
                        .padding(.horizontal, Metrics.gutter)
                        // Printed up from the bottom the first time.
                        .offset(y: shown || reduceMotion ? 0 : 90)
                        .rotationEffect(.degrees(shown || reduceMotion ? 0 : 3))
                        .zIndex(2)
                }
            }
        }
        .opacity(shown ? 1 : 0)
        .onAppear {
            summary = store.profileSummary()
            earned = store.achievements.statuses()
                .filter(\.isUnlocked)
                .sorted {
                    $0.definition.tier != $1.definition.tier
                        ? $0.definition.tier > $1.definition.tier
                        : ($0.unlockedAt ?? .distantPast) > ($1.unlockedAt ?? .distantPast)
                }
            withAnimation(reduceMotion ? nil : Motion.bouncy) { shown = true }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private var scrim: some View {
        Rectangle()
            .fill(reduceTransparency
                  ? AnyShapeStyle(Palette.canvas)
                  : AnyShapeStyle(.ultraThinMaterial))
            .overlay(Palette.shadow.opacity(0.28))
            .ignoresSafeArea()
            .onTapGesture {
                if walletOpen && focus != nil { putBack() } else { close() }
            }
            .accessibilityLabel("Close")
            .accessibilityAddTraits(.isButton)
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
                .matchedGeometryEffect(id: item, in: cards)

            if interactive {
                Text(walletOpen
                     ? "Swipe sideways to turn it over. Swipe down to put it back."
                     : "Swipe sideways to turn it over. Swipe down to open your wallet.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)
            } else {
                // The swipes are off here, so the hint would be wrong and the
                // back of the card and the wallet out of reach without these.
                cardControls
            }

            if !walletOpen { actions }
        }
    }

    /// What the swipes do, as buttons, for the accessibility sizes. Stacked,
    /// since that is the only place they show.
    private var cardControls: some View {
        VStack(spacing: 10) {
            softButton("Turn over", systemImage: "arrow.left.arrow.right") {
                turnRequest += 1
            }
            if walletOpen {
                softButton("Put back in wallet", systemImage: "arrow.down") { putBack() }
                softButton("Done", systemImage: "checkmark") { close() }
            } else {
                softButton("Open wallet", systemImage: "wallet.pass") { openWallet() }
            }
        }
    }

    /// The Settings button's look, for the card's controls.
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
                          onSwipeDown: { walletOpen ? putBack() : openWallet() },
                          swipeDownLabel: walletOpen ? "Put back in wallet" : "Open wallet")
        case .achievement(let code):
            if let status = earned.first(where: { $0.definition.code == code }) {
                // The same size it is in its pocket, so pulling it out moves
                // the card rather than resizing it.
                AchievementPassCard(status: status,
                                    width: WalletMetrics.cardWidth(in: width),
                                    interactive: interactive,
                                    turnRequest: turnRequest,
                                    onSwipeDown: putBack)
            }
        }
    }

    private var actions: some View {
        // Stacked at the accessibility sizes, under the card's own controls,
        // where two side by side would truncate.
        AdaptiveStack(horizontalSpacing: 10, verticalSpacing: 10) {
            Button {
                Haptics.tap()
                // The pill used to go straight to Settings, so the way there
                // stays one tap away.
                close { store.requestedTab = .settings }
            } label: {
                Label("Settings", systemImage: "gearshape")
                    .font(.appHeadline)
                    .foregroundStyle(Palette.accent)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(Capsule().fill(Palette.accentSoft))
            }
            .buttonStyle(PressableButtonStyle(haptic: false))

            Button {
                Haptics.tap()
                close()
            } label: {
                Text("Done")
                    .font(.appHeadline)
                    .foregroundStyle(Palette.canvas)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(Capsule().fill(Palette.accent))
            }
            .buttonStyle(PressableButtonStyle(haptic: false))
        }
    }

    // MARK: The wallet

    /// A pocket: the ticket's, or one per tier the student holds a badge in,
    /// rarest first.
    private struct Pocket: Identifiable {
        let id: String
        let title: String
        let items: [WalletItem]
        var isTicket: Bool { id == "ticket" }
    }

    private var pockets: [Pocket] {
        var result = [Pocket(id: "ticket", title: "Study pass", items: [.ticket])]
        for tier in AchievementTier.allCases.reversed() {
            let items = earned
                .filter { $0.definition.tier == tier }
                .map { WalletItem.achievement($0.definition.code) }
            if !items.isEmpty {
                result.append(Pocket(id: "tier.\(tier.rawValue)", title: tier.title, items: items))
            }
        }
        return result
    }

    /// Dark stitched leather rising from the bottom, the same in both schemes,
    /// with one pocket per tier. A pocket holding several badges shows the
    /// newest in front and the edges of two more behind it; tapping it fans
    /// them out, and tapping a card pulls it into the hand.
    private func wallet(height: CGFloat, width: CGFloat) -> some View {
        let cardWidth = WalletMetrics.cardWidth(in: width)
        return VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Wallet")
                        .font(.appTitle)
                        .foregroundStyle(WalletInk.text)
                    Text(walletCaption)
                        .font(.appFootnote)
                        .foregroundStyle(WalletInk.text.opacity(0.72))
                }
                Spacer(minLength: 8)
                Button {
                    Haptics.tap()
                    close()
                } label: {
                    Text("Done")
                        .font(.appHeadline)
                        .foregroundStyle(WalletInk.leather)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(WalletInk.text))
                        .hitTarget()
                }
                .buttonStyle(PressableButtonStyle(haptic: false))
            }
            .padding(.horizontal, 6)

            ScrollView(showsIndicators: false) {
                AXGate { isAX in
                    if isAX {
                        // Nothing overlaps at the accessibility sizes: a
                        // card's top strip grows past what a pocket shows.
                        VStack(spacing: 12) {
                            ForEach(pockets.flatMap(\.items), id: \.self) { item in
                                slot(item, cardWidth: cardWidth, opensPocket: nil)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 24)
                    } else {
                        VStack(spacing: 4) {
                            ForEach(pockets) { pocket in
                                pocketView(pocket, cardWidth: cardWidth)
                            }
                            if earned.isEmpty {
                                Text("Achievements you earn are kept here, in a pocket for each tier.")
                                    .font(.appFootnote)
                                    .foregroundStyle(WalletInk.text.opacity(0.72))
                                    .fixedSize(horizontal: false, vertical: true)
                                    .padding(.horizontal, 6)
                                    .padding(.top, 14)
                            }
                        }
                        // The last pocket's front runs on below its label.
                        .padding(.bottom, cardWidth / WalletMetrics.cardAspect)
                    }
                }
            }
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.top, 24)
        .frame(height: height, alignment: .top)
        .background(
            WalletLeather()
                .overlay {
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .inset(by: 9)
                        .stroke(WalletInk.stitch, style: StrokeStyle(lineWidth: 1.2, lineCap: .round, dash: [5, 4]))
                        .padding(.bottom, -60)
                }
                .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
                .shadow(color: Color.black.opacity(0.35), radius: 24, y: -4)
                // Runs off the bottom of the screen, so only the top corners
                // are ever seen.
                .padding(.bottom, -60)
                .ignoresSafeArea(edges: .bottom)
        )
    }

    /// One pocket. The cards are laid behind the pocket's front and only
    /// their top strips show above its lip; the front is drawn tall enough to
    /// hide the rest, and the next pocket down covers the front's lower part.
    /// Offsets and z-order only, so nothing here changes the page's layout.
    private func pocketView(_ pocket: Pocket, cardWidth: CGFloat) -> some View {
        let count = pocket.items.count
        let isOpen = openPocket == pocket.id && count > 1
        let peek = pocket.isTicket ? WalletMetrics.ticketPeek : WalletMetrics.cardPeek
        let cardHeight = pocket.isTicket ? WalletMetrics.passHeight
                                         : cardWidth / WalletMetrics.cardAspect
        let behind = min(count - 1, WalletMetrics.visibleSlivers)
        let lip = isOpen ? CGFloat(count - 1) * WalletMetrics.fanStep + peek
                         : CGFloat(behind) * WalletMetrics.sliver + peek
        return ZStack(alignment: .top) {
            ForEach(Array(pocket.items.enumerated()), id: \.element) { index, item in
                let rise = CGFloat(behind - min(index, behind)) * WalletMetrics.sliver
                slot(item, cardWidth: cardWidth,
                     opensPocket: !isOpen && count > 1 ? pocket.id : nil)
                    .offset(y: isOpen ? CGFloat(index) * WalletMetrics.fanStep : rise)
                    // Closed, the newest is in front; fanned, each card lies
                    // over the one above it.
                    .zIndex(isOpen ? Double(index) : -Double(index))
                    .accessibilityHidden(!isOpen && index > 0)
            }

            Button {
                Haptics.tap()
                if count > 1 {
                    withAnimation(move) { openPocket = isOpen ? nil : pocket.id }
                } else if let only = pocket.items.first {
                    withAnimation(move) { focus = only }
                }
            } label: {
                WalletPocketFront(label: pocket.title,
                                  detail: count > 1 ? "\(count)" : nil,
                                  isOpen: count > 1 ? isOpen : nil,
                                  height: cardHeight - peek + WalletMetrics.pocketFace)
            }
            .buttonStyle(.plain)
            .offset(y: lip)
            .zIndex(1_000)
            .accessibilityLabel(count > 1 ? "\(pocket.title), \(count) achievements" : slotLabel(pocket.items[0]))
            .accessibilityHint(count > 1 ? (isOpen ? "Closes the pocket" : "Opens the pocket")
                                         : "Takes it out of the wallet")
        }
        .frame(height: lip + WalletMetrics.pocketFace, alignment: .top)
        .frame(maxWidth: .infinity)
    }

    private var walletCaption: String {
        switch earned.count {
        case 0:  return "Your ticket"
        case 1:  return "Your ticket and 1 achievement"
        default: return "Your ticket and \(earned.count) achievements"
        }
    }

    /// A card in a pocket, or the gap it leaves while it is in the hand. In a
    /// closed pocket holding several, a tap opens the pocket instead.
    private func slot(_ item: WalletItem, cardWidth: CGFloat, opensPocket: String?) -> some View {
        Button {
            Haptics.tap()
            withAnimation(move) {
                if let opensPocket { openPocket = opensPocket } else { focus = item }
            }
        } label: {
            if focus == item {
                Color.clear.frame(width: cardWidth, height: slotHeight(item, cardWidth: cardWidth))
            } else {
                pass(item, cardWidth: cardWidth)
                    .matchedGeometryEffect(id: item, in: cards)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(slotLabel(item))
        .accessibilityHint(opensPocket == nil ? "Takes it out of the wallet" : "Opens the pocket")
    }

    private func slotHeight(_ item: WalletItem, cardWidth: CGFloat) -> CGFloat {
        if case .ticket = item { return WalletMetrics.passHeight }
        return cardWidth / WalletMetrics.cardAspect
    }

    @ViewBuilder
    private func pass(_ item: WalletItem, cardWidth: CGFloat) -> some View {
        switch item {
        case .ticket:
            TicketPass(summary: summary)
                .frame(width: cardWidth)
        case .achievement(let code):
            if let status = earned.first(where: { $0.definition.code == code }) {
                BadgeCardFace(status: status, width: cardWidth)
                    .shadow(color: Color.black.opacity(0.35), radius: 5, x: 0, y: -1)
            }
        }
    }

    private func slotLabel(_ item: WalletItem) -> String {
        switch item {
        case .ticket: return "Study pass, number \(summary.ticketNumber)"
        case .achievement(let code):
            guard let def = AchievementService.definition(code: code) else { return code }
            return "\(def.title), \(def.tier.title)"
        }
    }

    // MARK: Moves

    private func openWallet() {
        withAnimation(move) {
            walletOpen = true
            openPocket = nil
            focus = nil
        }
    }

    private func putBack() {
        withAnimation(move) { focus = nil }
    }

    private func close(then after: (() -> Void)? = nil) {
        withAnimation(reduceMotion ? nil : Motion.quick) { shown = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0 : 0.16)) {
            onClose()
            after?()
        }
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
