//
//  PrivacyConsentView.swift
//  LCVI DECA Study App
//
//  Privacy notice shown after the intro and before onboarding. The summary
//  appears first, the full notice scrolls, and the accept button stays visible.
//

import SwiftUI

struct PrivacyConsentView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.glassReduceMotion) private var reduceMotion

    var onAccept: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: Metrics.stackSpacing) {
                VStack(alignment: .leading, spacing: 12) {
                    HeroLabel("Before you start")
                    Text("Your study data stays on this phone")
                        .font(.appLargeTitle)
                        .tracking(-1)
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }
                .padding(.horizontal, 24)
                .padding(.top, 20)
                .blueHero(bottom: 28)

                PrivacyPolicyBody(showsSummary: true)
                    .padding(.horizontal, Metrics.gutter)
            }
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { footer }
        .appCanvas()
        .statusInk(overBlue: true)
    }

    /// Keeps the accept button visible while the notice scrolls.
    private var footer: some View {
        VStack(spacing: 10) {
            Text("By continuing you confirm you have read this notice.")
                .font(.appFootnote)
                .foregroundStyle(Palette.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            PrimaryButton(title: "Accept and continue", systemImage: "checkmark.shield") {
                Haptics.success()
                store.settings.acceptPrivacyPolicy()
                withAnimation(reduceMotion ? .easeOut(duration: 0.18) : Motion.page) {
                    onAccept()
                }
            }
            .accessibilityHint("Accepts the privacy notice and starts setting up the app")
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.top, 18)
        .padding(.bottom, 10)
        .background {
            Palette.card
                .clipShape(TopRounded(radius: Metrics.heroRadius))
                .shadow(color: Palette.heroTop.opacity(0.14), radius: 18, y: -6)
                .ignoresSafeArea(edges: .bottom)
        }
    }
}
