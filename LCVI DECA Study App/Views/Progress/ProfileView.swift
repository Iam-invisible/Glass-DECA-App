//
//  ProfileView.swift
//  LCVI DECA Study App
//
//  The student's profile, shown over the app as a ticket stub: a coloured header, the
//  lifetime figures, a perforation with a notch cut from each edge, and a
//  tear-off stub carrying a barcode and the ticket number.
//
//  Every figure comes from `AppStore.profileSummary()`, which only reads what
//  an install already stores, so an existing student's ticket shows their
//  whole history the first time it opens.
//

import SwiftUI

/// Opened from Progress's Profile pill and drawn at the app root, so it sits
/// over the tab bar the way the coin guide does. The ticket owns the middle of
/// the screen, so it leans the moment a finger lands, like the badge in a
/// celebration.
struct ProfileOverlay: View {
    let onClose: () -> Void

    @EnvironmentObject private var store: AppStore
    @Environment(\.glassReduceMotion) private var reduceMotion
    @Environment(\.glassReduceTransparency) private var reduceTransparency

    @State private var summary = ProfileSummary()
    @State private var shown = false

    var body: some View {
        ZStack {
            Rectangle()
                .fill(reduceTransparency
                      ? AnyShapeStyle(Palette.canvas)
                      : AnyShapeStyle(.ultraThinMaterial))
                .overlay(Palette.shadow.opacity(0.28))
                .ignoresSafeArea()
                .onTapGesture { close() }
                .accessibilityLabel("Close")
                .accessibilityAddTraits(.isButton)

            // The whole ticket on screen where it fits, so it can lean on
            // touch. Where it does not (a small phone, or large text) it
            // scrolls instead, and a lean then needs a hold so the scroll
            // still works — `TiltCard`'s own rule.
            ViewThatFits(in: .vertical) {
                layout(pressToTilt: false)
                ScrollView { layout(pressToTilt: true) }
            }
            .padding(.horizontal, Metrics.gutter)
            // Printed out of the bottom of the screen and settling.
            .offset(y: shown || reduceMotion ? 0 : 90)
            .rotationEffect(.degrees(shown || reduceMotion ? 0 : 3))
            .opacity(shown ? 1 : 0)
        }
        .onAppear {
            summary = store.profileSummary()
            withAnimation(reduceMotion ? nil : Motion.bouncy) { shown = true }
        }
        .accessibilityAddTraits(.isModal)
    }

    private func layout(pressToTilt: Bool) -> some View {
        VStack(spacing: Metrics.stackSpacing) {
            ProfileTicket(summary: summary, pressToTilt: pressToTilt)
            actions
        }
        .padding(.vertical, 12)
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

    private func close(then after: (() -> Void)? = nil) {
        withAnimation(reduceMotion ? nil : Motion.quick) { shown = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0 : 0.16)) {
            onClose()
            after?()
        }
    }
}

// MARK: - The ticket

struct ProfileTicket: View {
    let summary: ProfileSummary
    /// A hold before the lean, for when the ticket sits in a scroll view.
    var pressToTilt: Bool = false

    @Environment(\.glassReduceMotion) private var reduceMotion
    /// 0 shows accuracy, 180 shows the wrong count. An angle rather than a
    /// flag so the cell can turn over rather than swap.
    @State private var flip: Double = 0
    /// Where the perforation falls, measured off the main section so the
    /// notches land on it at any text size.
    @State private var perforation: CGFloat = 0

    private let notch: CGFloat = 12
    private let radius: CGFloat = Metrics.cardRadius

    private var shape: TicketShape {
        TicketShape(notchY: perforation, notchRadius: notch, cornerRadius: radius)
    }

    var body: some View {
        // Leans toward the finger, like the achievement badges. Its outline is
        // handed over so the highlight follows the notches, and the ticket is
        // left unclipped so its shadow survives.
        TiltCard(maxAngle: 8,
                 activation: pressToTilt ? .press : .touch,
                 cornerRadius: radius,
                 shape: AnyShape(shape),
                 clipsContent: false) {
            ticket
        }
    }

    private var ticket: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                header
                VStack(alignment: .leading, spacing: 20) {
                    figures
                    Rectangle().fill(Palette.stroke).frame(height: 1)
                    details
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 22)
            }
            .background(GeometryReader { geo in
                Color.clear.preference(key: PerforationKey.self, value: geo.size.height)
            })

            perforationLine
            stub
        }
        .clipShape(shape)
        .background(
            // Shadow the shape only, the way `CardBackground` does.
            shape
                .fill(Palette.card)
                .shadow(color: Palette.shadow.opacity(0.08), radius: 18, x: 0, y: 8)
        )
        .onPreferenceChange(PerforationKey.self) { perforation = $0 }
    }

    // MARK: Header band

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("GLASS · STUDY PASS")
                    .font(.appCaptionBold)
                    .tracking(1.4)
                Spacer(minLength: 8)
                Text("No. \(String(summary.serial))")
                    .font(.numeric(12, weight: .semibold))
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(summary.trackCode)
                    .font(.appDisplay(44))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(summary.eventName ?? summary.trackTitle)
                    .font(.appFootnote)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        // Page ink on a filled accent, which every theme is measured to clear.
        .foregroundStyle(Palette.canvas)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 20)
        .background(Palette.accent)
        .accessibilityElement(children: .combine)
    }

    // MARK: Lifetime figures

    private var figures: some View {
        AdaptiveStack(horizontalSpacing: 0, verticalSpacing: 14) {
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
                Rectangle().fill(Palette.stroke).frame(width: 1, height: 40)
            }
        }
    }

    private func figure(label: String, value: String, symbol: String? = nil) -> some View {
        VStack(spacing: 5) {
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
                .font(.numeric(24, weight: .bold))
                .foregroundStyle(Palette.textPrimary)
                .lineLimit(1)
                .axScale(0.6)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    /// Accuracy, which turns over to the wrong count when tapped and back
    /// again on the next tap. The wrong count is never on the ticket unless
    /// the student asks for it.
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

    // MARK: Details

    private var details: some View {
        VStack(alignment: .leading, spacing: 18) {
            pair(detail("Day streak", summary.currentStreak.formatted(),
                        caption: "Best \(summary.longestStreak.formatted())"),
                 detail("Days studied", summary.daysStudied.formatted(),
                        caption: sinceCaption))
            pair(detail("Time studied", timeStudied, caption: nil),
                 detail("Cluster exams", summary.examCount.formatted(),
                        caption: summary.bestExamScore.map { "Best \(Int($0.rounded()))%" } ?? "None yet"))
            pair(detail("Mistakes fixed", summary.mistakesFixed.formatted(),
                        caption: "\(summary.mistakesOpen.formatted()) still open"),
                 detail("Achievements",
                        "\(summary.achievementsUnlocked) of \(summary.achievementsTotal)",
                        caption: nil))
            pair(detail("Roleplays", summary.roleplays.formatted(), caption: nil),
                 detail("Quick Thinks", summary.quickThinks.formatted(), caption: nil))
        }
    }

    private func pair<A: View, B: View>(_ a: A, _ b: B) -> some View {
        AdaptiveStack(horizontalSpacing: 16, verticalSpacing: 18) {
            a
            b
        }
    }

    private func detail(_ label: String, _ value: String, caption: String?) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.appCaption)
                .foregroundStyle(Palette.textSecondary)
            Text(value)
                .font(.numeric(18, weight: .semibold))
                .foregroundStyle(Palette.textPrimary)
                .lineLimit(1)
                .axScale(0.7)
            if let caption {
                Text(caption)
                    .font(.appCaption)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var sinceCaption: String {
        guard let first = summary.firstDay else { return "None yet" }
        return "Since \(first.formatted(.dateTime.day().month(.abbreviated).year()))"
    }

    private var timeStudied: String {
        let minutes = Int(summary.secondsStudied / 60)
        guard minutes >= 60 else { return "\(minutes)m" }
        return "\((minutes / 60).formatted())h \(minutes % 60)m"
    }

    // MARK: Perforation and stub

    private var perforationLine: some View {
        Line()
            .stroke(Palette.textSecondary.opacity(0.45),
                    style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [0.1, 6]))
            .frame(height: 1.5)
            .padding(.horizontal, notch + 8)
            .decorative()
    }

    private var stub: some View {
        VStack(spacing: 10) {
            TicketBarcode(seed: UInt64(summary.serial))
                .frame(height: 40)
                .decorative()
            HStack {
                Text("No. \(String(summary.serial))")
                Spacer(minLength: 8)
                Text(issuedLine)
            }
            .font(.appCaption)
            .foregroundStyle(Palette.textSecondary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 18)
        .accessibilityElement(children: .combine)
    }

    private var issuedLine: String {
        guard let first = summary.firstDay else { return "Not issued yet" }
        return "Issued \(first.formatted(.dateTime.day().month(.abbreviated).year()))"
    }
}

// MARK: - Pieces

private struct PerforationKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

/// One face of a card turning about its vertical axis. `Animatable`, so the
/// face hides at the exact frame it turns edge-on instead of cross-fading
/// with a mirrored copy of the other side (§8.10).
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

/// Decorative bars, seeded by the ticket number so a student's stub is the
/// same every time it opens. `SplitMix64`, not `hashValue` (§8.35).
private struct TicketBarcode: View {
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
