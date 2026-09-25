//
//  WhatsNewOverlay.swift
//  LCVI DECA Study App
//
//  Asks a returning student whether they want to see what an update added,
//  then lists it. Drawn at the app root over the tab bar, the way the guide's
//  invitation is, and styled like it so the two read as one family.
//

import SwiftUI

struct WhatsNewOverlay: View {
    /// True when opened from Settings, which is already a request to see the
    /// list, so there is nothing to ask first.
    var startsWithList = false
    /// Close, then start the app guide on the Study screen.
    let onTour: () -> Void
    /// Close. Either way the version counts as seen, so a student who says
    /// "Not now" is not asked again at every launch.
    let onClose: () -> Void

    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var showingList = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
                .accessibilityHidden(true)

            if showingList || startsWithList {
                list
                    .transition(reduceMotion ? .opacity
                                : .opacity.combined(with: .scale(scale: 0.96)))
            } else {
                prompt
                    .transition(.opacity)
            }
        }
        .accessibilityAddTraits(.isModal)
    }

    // MARK: The question

    private var prompt: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: "sparkles")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Palette.accent)
                .decorative()
            Text("Glass has been updated")
                .font(.appTitle)
                .foregroundStyle(Palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text("This version adds 15,000 practice questions and a wallet for your achievements, along with other changes.")
                .font(.appFootnote)
                .foregroundStyle(Palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            PrimaryButton(title: "See what's new", systemImage: "arrow.right") {
                Haptics.tap()
                withAnimation(reduceMotion ? nil : Motion.gentle) { showingList = true }
            }
            .padding(.top, 2)
            Button("Not now") { onClose() }
                .font(.appFootnote.weight(.medium))
                .foregroundStyle(Palette.textTertiary)
                .frame(maxWidth: .infinity)
                .padding(.top, 2)
                .accessibilityHint("You can see it later from Settings")
        }
        .padding(17)
        .background(cardBackground)
        .padding(.horizontal, 34)
    }

    // MARK: The list

    private var list: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("What's new")
                .font(.appTitle)
                .foregroundStyle(Palette.textPrimary)
                .padding(.bottom, Metrics.headerGap)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(WhatsNew.items.enumerated()), id: \.element.id) { index, item in
                        if index > 0 {
                            Divider().overlay(Palette.stroke)
                        }
                        row(item)
                            .padding(.vertical, 12)
                            .appearIn(index)
                    }
                }
            }

            VStack(spacing: 8) {
                PrimaryButton(title: "Take the tour", systemImage: "arrow.right") {
                    Haptics.tap()
                    onTour()
                }
                Button("Done") { onClose() }
                    .font(.appFootnote.weight(.medium))
                    .foregroundStyle(Palette.textTertiary)
                    .frame(maxWidth: .infinity)
                    .hitTarget()
            }
            .padding(.top, 12)
        }
        .padding(17)
        .background(cardBackground)
        .padding(.horizontal, Metrics.gutter)
        .padding(.vertical, 24)
    }

    private func row(_ item: WhatsNew.Item) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: item.symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Palette.accent)
                .frame(width: 26, height: 26)
                .decorative()
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(.appCallout.weight(.semibold))
                    .foregroundStyle(Palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(item.detail)
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
            .fill(Palette.card)
            .shadow(color: Palette.shadow.opacity(0.3), radius: 24, y: 8)
    }
}
