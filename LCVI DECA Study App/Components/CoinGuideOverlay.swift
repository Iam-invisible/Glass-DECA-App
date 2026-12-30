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
            ("checkmark", "Correct answer",   "For each correct practice answer", "+\(CoinRate.correctAnswer)"),
            ("xmark",         "Incorrect answer", "For each wrong practice answer",   "+\(CoinRate.answer)"),
            ("target",                "Daily goal",       "Meet your question goal",       "+\(CoinRate.dailyGoal)"),
            ("rosette",               "Achievement",      "Harder achievements pay more",
             "+\(CoinRate.achievementRange(.common).lowerBound)–\(CoinRate.achievementRange(.legendary).upperBound.formatted())"),
            ("flame",            "Streak milestone",
             "Every \(StreakRules.daysPerFreeze) days in a row, unless you already hold \(StreakRules.maxFreezes) freezes",
             "+\(CoinRate.streakMilestone)"),
        ]
    }

    var body: some View {
        ZStack {
            ModalDim(reduceTransparency: reduceTransparency) { close() }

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

    /// The balance on the blue, then where coins come from on the white, the
    /// way every page of the app is laid out.
    private var card: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    HeroLabel("Earning coins")
                    TwoTone.hero(coins.formatted(), coins == 1 ? "coin" : "coins", size: 58)
                }
                Spacer(minLength: 0)
                AXGate { isAX in
                    if !isAX { CoinFace(size: 68, onBlue: true) }
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 20)
            .padding(.bottom, 18)
            .background(HeroBackground())

            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    if index > 0 { RowLine() }
                    HStack(spacing: 12) {
                        IconWell(symbol: row.symbol)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(row.title)
                                .font(.appBodyMedium)
                                .foregroundStyle(Palette.textPrimary)
                            Text(row.detail)
                                .font(.appFootnote)
                                .foregroundStyle(Palette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 8)
                        Text(row.amount)
                            .font(.appSans(19, weight: .medium))
                            .tracking(-0.5)
                            .monospacedDigit()
                            .foregroundStyle(Palette.textPrimary)
                            .fixedSize()
                    }
                    .padding(.vertical, 9)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(row.title), \(row.detail), \(row.amount.replacingOccurrences(of: "–", with: " to ")) coins")
                }

                Text("Cluster exam answers earn no coins, but they count toward your daily goal. Spend coins in the Shop. Nothing in this app costs real money.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
                    .padding(.bottom, 16)

                PrimaryButton(title: "Done") { close() }
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 18)
        }
        .background(Palette.card)
        .clipShape(RoundedRectangle(cornerRadius: Metrics.heroRadius, style: .continuous))
    }

    private func close() {
        Haptics.tap()
        withAnimation(reduceMotion ? nil : Motion.quick) { shown = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16, execute: onClose)
    }
}
