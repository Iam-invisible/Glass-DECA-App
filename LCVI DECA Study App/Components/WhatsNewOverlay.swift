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

    @EnvironmentObject private var store: AppStore
    @Environment(\.glassReduceMotion) private var reduceMotion
    /// Read as the card opens, because closing it marks the version seen.
    @State private var fromFirstVersion = false
    @State private var showingList = false
    /// The prompt arrives on a timer while the student is tapping around, so
    /// the dim ignores taps for a moment: a stray tap must not close it for
    /// good.
    @State private var dimArmed = false

    var body: some View {
        ZStack {
            Palette.heroTop.opacity(0.62)
                .ignoresSafeArea()
                // A third way out, beside the two buttons. Every exit marks
                // the version seen, so closing here never brings it back.
                .onTapGesture { if dimArmed { onClose() } }
                .accessibilityHidden(true)

            if showingList || startsWithList {
                list
                    .transition(reduceMotion ? .opacity
                                : .opacity.combined(with: .scale(scale: 0.96)))
            } else {
                prompt
                    .scrollsWhenTall()
                    .transition(.opacity)
            }
        }
        // A container first, so the modal trait belongs to the overlay as a
        // whole and VoiceOver cannot swipe out into the app behind it.
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { onClose() }
        .onAppear {
            fromFirstVersion = store.settings.seenWhatsNewVersion < 1
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { dimArmed = true }
        }
    }

    // MARK: The question

    private var prompt: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: "sparkles")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Palette.textPrimary)
                .decorative()
            Text("Glass has been updated")
                .font(.appTitle)
                .foregroundStyle(Palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text("Glass has a new look, concepts to swipe through and more ways to practise for your event.")
                .font(.appFootnote)
                .foregroundStyle(Palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            PrimaryButton(title: "See what's new", systemImage: "arrow.right") {
                Haptics.tap()
                withAnimation(reduceMotion ? nil : Motion.gentle) { showingList = true }
            }
            .padding(.top, 2)
            // The target goes on the label, where a Button takes its taps.
            // Secondary ink: tertiary is under 4.5:1 on a card.
            Button { onClose() } label: {
                // hitOutset rather than hitTarget: a 44pt frame would make
                // the card taller at default text sizes (§5b).
                Text("Not now")
                    .font(.appFootnote.weight(.medium))
                    .foregroundStyle(Palette.textSecondary)
                    .frame(maxWidth: .infinity)
                    .hitOutset(visibleHeight: 18)
            }
            .buttonStyle(.plain)
            .padding(.top, 2)
            .accessibilityHint("You can see it later from Settings")
        }
        .padding(22)
        .background(cardBackground)
        .padding(.horizontal, 34)
    }

    // MARK: The list

    private var list: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("What's new in 3.0")
                .font(.appTitle)
                .foregroundStyle(Palette.textPrimary)
                .padding(.bottom, 4)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(WhatsNew.items.enumerated()), id: \.element.id) { index, item in
                        if index > 0 {
                            RowLine()
                        }
                        row(item)
                            .padding(.vertical, 12)
                            .appearIn(index)
                    }
                    if fromFirstVersion {
                        Text("Also new since 1.0")
                            .font(.appSectionTitle)
                            .foregroundStyle(Palette.textPrimary)
                            .padding(.top, 22)
                            .accessibilityAddTraits(.isHeader)
                        ForEach(WhatsNew.earlier) { item in
                            if item.id != WhatsNew.earlier.first?.id { RowLine() }
                            row(item).padding(.vertical, 12)
                        }
                    }
                }
            }

            VStack(spacing: 8) {
                PrimaryButton(title: "Take the tour", systemImage: "arrow.right") {
                    Haptics.tap()
                    onTour()
                }
                Button { onClose() } label: {
                    Text("Done")
                        .font(.appFootnote.weight(.medium))
                        .foregroundStyle(Palette.textSecondary)
                        .frame(maxWidth: .infinity)
                        .hitTarget()
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 12)
        }
        .padding(22)
        .background(cardBackground)
        .padding(.horizontal, Metrics.gutter)
        .padding(.vertical, 24)
    }

    private func row(_ item: WhatsNew.Item) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: item.symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Palette.textPrimary)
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
