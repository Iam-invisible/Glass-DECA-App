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
    @Environment(\.glassReduceTransparency) private var reduceTransparency

    var onAccept: () -> Void

    var body: some View {
        ZStack {
            IntroBackdrop(opacity: 1, drift: true)

            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: Metrics.sectionSpacing) {
                        header
                        PrivacyPolicyBody(showsSummary: true)
                    }
                    .padding(.horizontal, Metrics.gutter)
                    .padding(.top, 14)
                    .padding(.bottom, 24)
                }

                footer
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Before you start")
                .font(.appCaptionBold)
                .foregroundStyle(Palette.accent)

            Text("Your privacy")
                .font(.appLargeTitle)
                .foregroundStyle(Palette.textPrimary)

            Text("Glass keeps your study data on this phone. Review and accept the notice to continue.")
                .font(.appCallout)
                .foregroundStyle(Palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appearBeat(0.05)
    }

    /// Keeps the accept button visible while the notice scrolls.
    private var footer: some View {
        VStack(spacing: 10) {
            Divider().overlay(Palette.stroke)

            Text("By continuing you confirm you have read this notice.")
                .font(.appCaption)
                .foregroundStyle(Palette.textTertiary)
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
        .padding(.top, 10)
        .padding(.bottom, 14)
        // Use an opaque footer when reduced transparency is enabled.
        .background(reduceTransparency
                    ? AnyShapeStyle(Palette.card)
                    : AnyShapeStyle(.regularMaterial))
    }
}
