//
//  CoinGuideOverlay.swift
//  LCVI DECA Study App
//
//  What tapping the coin balance opens: where coins come from, and how many.
//
//  Reads each amount from `CoinRate` so the displayed rates stay current.
//

import SwiftUI

struct CoinGuideOverlay: View {
    let coins: Int
    let onClose: () -> Void

    @Environment(\.glassReduceMotion) private var reduceMotion
    @Environment(\.glassReduceTransparency) private var reduceTransparency
    @State private var shown = false

    /// Source of truth is `CoinRate`; only the wording lives here.
    ///
    /// The first two rows are alternatives. A correct answer pays
    /// `correctAnswer` instead of `answer`. Both are paid in practice only:
    /// `finishMockExam` never mints per answer.
    ///
    /// The milestone pays with the streak freeze it earns, so it passes
    /// unpaid while the student already holds the most freezes allowed.
    private var rows: [(symbol: String, title: String, detail: String, amount: String)] {
        [
            ("checkmark.circle.fill", "Correct answer",   "For each correct practice answer", "+\(CoinRate.correctAnswer)"),
            ("circle.dashed",         "Incorrect answer", "For each wrong practice answer",   "+\(CoinRate.answer)"),
            ("target",                "Daily goal",       "Meet your question goal",       "+\(CoinRate.dailyGoal)"),
            ("rosette",               "Achievement",      "Harder achievements pay more",
             "+\(CoinRate.achievementRange(.common).lowerBound)–\(CoinRate.achievementRange(.legendary).upperBound.formatted())"),
            ("flame.fill",            "Streak milestone",
             "Every \(StreakRules.daysPerFreeze) days in a row, unless you already hold \(StreakRules.maxFreezes) freezes",
             "+\(CoinRate.streakMilestone)"),
        ]
    }

    var body: some View {
        ZStack {
            // Keep the underlying screen visible behind the panel.
            Rectangle()
                // Use an opaque scrim when Reduce Transparency is enabled.
                .fill(reduceTransparency
                      ? AnyShapeStyle(Palette.canvas)
                      : AnyShapeStyle(.ultraThinMaterial))
                .overlay(Palette.shadow.opacity(0.28))
                .ignoresSafeArea()
                .onTapGesture { close() }
                .accessibilityLabel("Close")
                .accessibilityAddTraits(.isButton)

            card
                .padding(.horizontal, Metrics.gutter)
                .scrollsWhenTall()
                .scaleEffect(shown || reduceMotion ? 1 : 0.94)
                .opacity(shown ? 1 : 0)
        }
        // Modal as a container, so VoiceOver stays in the guide rather than
        // swiping out into the screen and tab bar behind it.
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { close() }
        .onAppear {
            withAnimation(reduceMotion ? nil : Motion.bouncy) { shown = true }
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: Metrics.stackSpacing) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Earning coins")
                        .font(.appTitle)
                        .foregroundStyle(Palette.textPrimary)
                    Text("Coins only come from studying.")
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                }
                Spacer(minLength: 8)
                HStack(spacing: 5) {
                    Image(systemName: "circle.hexagongrid.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Palette.emphasis)
                    Text("\(coins)")
                        .font(.numeric(17, weight: .semibold))
                        .foregroundStyle(Palette.textPrimary)
                }
            }

            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    if index > 0 { Divider().overlay(Palette.stroke) }
                    HStack(spacing: 12) {
                        Image(systemName: row.symbol)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Palette.emphasis)
                            .frame(width: 22)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(row.title)
                                .font(.appBodyMedium)
                                .foregroundStyle(Palette.textPrimary)
                            Text(row.detail)
                                .font(.appCaption)
                                .foregroundStyle(Palette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 8)
                        // Ink, not emphasis: the glyph carries the colour, and
                        // emphasis is under 4.5:1 for text in dark mode.
                        Text(row.amount)
                            .font(.numeric(16, weight: .semibold))
                            .foregroundStyle(Palette.textPrimary)
                    }
                    .padding(.vertical, 10)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(row.title), \(row.detail), \(row.amount.replacingOccurrences(of: "–", with: " to ")) coins")
                }
            }

            Text("Cluster exam answers earn no coins, but they count toward your daily goal. Spend coins in the Shop. Nothing in this app costs real money.")
                .font(.appCaption)
                .foregroundStyle(Palette.textTertiary)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                close()
            } label: {
                Text("Done")
                    .font(.appHeadline)
                    .foregroundStyle(Palette.card)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(Capsule().fill(Palette.accent))
            }
            .buttonStyle(PressableButtonStyle(haptic: false))
        }
        .appCard(padding: 18)
    }

    private func close() {
        Haptics.tap()
        withAnimation(reduceMotion ? nil : Motion.quick) { shown = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16, execute: onClose)
    }
}
