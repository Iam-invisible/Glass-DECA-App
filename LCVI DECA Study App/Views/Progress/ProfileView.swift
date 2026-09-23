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
    @Namespace private var cards

    private var move: Animation? {
        reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.82)
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                scrim

                if walletOpen {
                    wallet(height: geo.size.height * 0.84)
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
                    inHand(focus)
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
    /// works; VoiceOver's Turn over and wallet actions still do.
    private func inHand(_ item: WalletItem) -> some View {
        AXGate { isAX in
            if isAX {
                ScrollView { column(item, interactive: false).padding(.vertical, 12) }
            } else {
                column(item, interactive: true)
                    .frame(maxHeight: .infinity)
            }
        }
    }

    private func column(_ item: WalletItem, interactive: Bool) -> some View {
        VStack(spacing: Metrics.stackSpacing) {
            card(item, interactive: interactive)
                .matchedGeometryEffect(id: item, in: cards)

            Text(walletOpen
                 ? "Swipe sideways to turn it over. Swipe down to put it back."
                 : "Swipe sideways to turn it over. Swipe down to open your wallet.")
                .font(.appFootnote)
                .foregroundStyle(Palette.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)

            if !walletOpen { actions }
        }
    }

    @ViewBuilder
    private func card(_ item: WalletItem, interactive: Bool) -> some View {
        switch item {
        case .ticket:
            ProfileTicket(summary: summary,
                          interactive: interactive,
                          onSwipeDown: { walletOpen ? putBack() : openWallet() },
                          swipeDownLabel: walletOpen ? "Put back in wallet" : "Open wallet")
        case .achievement(let code):
            if let status = earned.first(where: { $0.definition.code == code }) {
                AchievementPassCard(status: status,
                                    interactive: interactive,
                                    onSwipeDown: putBack)
            }
        }
    }

    private var actions: some View {
        HStack(spacing: 10) {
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

    private func wallet(height: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: Metrics.stackSpacing) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Wallet")
                        .font(.appTitle)
                        .foregroundStyle(Palette.textPrimary)
                    Text(walletCaption)
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                }
                Spacer(minLength: 8)
                Button {
                    Haptics.tap()
                    close()
                } label: {
                    Text("Done")
                        .font(.appHeadline)
                        .foregroundStyle(Palette.canvas)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(Palette.accent))
                        .hitTarget()
                }
                .buttonStyle(PressableButtonStyle(haptic: false))
            }

            ScrollView(showsIndicators: false) {
                // Negative spacing stacks the passes so each shows only its
                // top band, the way cards sit in a wallet; the last one shows
                // whole.
                VStack(spacing: WalletMetrics.peek - WalletMetrics.passHeight) {
                    slot(.ticket)
                    ForEach(earned) { status in
                        slot(.achievement(status.definition.code))
                    }
                }
                .padding(.bottom, 24)
            }

            if earned.isEmpty {
                Text("Achievements you earn are kept here.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
            }
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.top, 22)
        .frame(height: height, alignment: .top)
        .background(
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .fill(Palette.canvas)
                .shadow(color: Palette.shadow.opacity(0.18), radius: 24, y: -4)
                // Runs off the bottom of the screen, so only the top corners
                // are ever seen.
                .padding(.bottom, -60)
                .ignoresSafeArea(edges: .bottom)
        )
    }

    private var walletCaption: String {
        switch earned.count {
        case 0:  return "Your ticket"
        case 1:  return "Your ticket and 1 achievement"
        default: return "Your ticket and \(earned.count) achievements"
        }
    }

    /// A pass in the stack, or the gap it leaves while it is in the hand.
    private func slot(_ item: WalletItem) -> some View {
        Button {
            Haptics.tap()
            withAnimation(move) { focus = item }
        } label: {
            if focus == item {
                Color.clear.frame(height: WalletMetrics.passHeight)
            } else {
                pass(item)
                    .matchedGeometryEffect(id: item, in: cards)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(slotLabel(item))
        .accessibilityHint("Takes it out of the wallet")
    }

    @ViewBuilder
    private func pass(_ item: WalletItem) -> some View {
        switch item {
        case .ticket:
            TicketPass(summary: summary)
        case .achievement(let code):
            if let status = earned.first(where: { $0.definition.code == code }) {
                AchievementPassFront(status: status, large: false)
                    .frame(height: WalletMetrics.passHeight, alignment: .top)
                    .background(Palette.card)
                    .clipShape(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous))
                    .background(
                        RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                            .fill(Palette.card)
                            .shadow(color: Palette.shadow.opacity(0.12), radius: 10, y: -2)
                    )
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
    var interactive: Bool = true
    var onSwipeDown: () -> Void
    var swipeDownLabel: String

    @Environment(\.glassReduceMotion) private var reduceMotion
    /// 0 shows accuracy, 180 shows the wrong count.
    @State private var flip: Double = 0
    /// The taller of the two sides' upper sections. Both are drawn at it so
    /// the perforation, and the notches cut at it, line up on both faces.
    @State private var upper: CGFloat = 0

    private let notch: CGFloat = 12

    private var shape: TicketShape {
        TicketShape(notchY: upper + 0.75, notchRadius: notch, cornerRadius: Metrics.cardRadius)
    }

    var body: some View {
        HandheldCard(shape: AnyShape(shape),
                     interactive: interactive,
                     onSwipeDown: onSwipeDown,
                     swipeDownLabel: swipeDownLabel) {
            side(upper: frontUpper, lower: frontStub)
        } back: {
            side(upper: backUpper, lower: backStub)
        }
        .onPreferenceChange(UpperKey.self) { upper = $0 }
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
                .padding(.vertical, 16)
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
        .background(Palette.accent)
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

    private var frontStub: some View {
        VStack(spacing: 8) {
            TicketBarcode(seed: summary.barcodeSeed)
                .frame(height: 28)
                .decorative()
            HStack {
                Text("No. \(summary.ticketNumber)")
                Spacer(minLength: 8)
                Text("Joined \(summary.joinedOn.formatted(.dateTime.day().month(.abbreviated).year()))")
            }
            .font(.appCaption)
            .foregroundStyle(Palette.textSecondary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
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
