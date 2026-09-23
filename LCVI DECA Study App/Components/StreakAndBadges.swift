//
//  StreakAndBadges.swift
//  LCVI DECA Study App
//
//  Streak badge, achievement badges, cluster picker and goal stepper.
//

import SwiftUI

// MARK: - Streak badge

struct AchievementBadge: View {
    let status: AchievementStatus
    var size: CGFloat = 72
    /// Compact grids hide the caption so rows stay an even height.
    var showsTitle: Bool = true
    /// A pip ladder under the badge, for grids with no room for the name.
    var showsTier: Bool = false

    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var shine = false

    private var tint: Color {
        guard status.isUnlocked else { return Palette.inactive }
        return status.definition.tier.tint
    }

    var body: some View {
        VStack(spacing: 7) {
            ZStack {
                // Raised cards mark earned badges; sunken cards mark locked ones.
                RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                    .fill(status.isUnlocked ? Palette.card : Palette.cardSunken)
                    .shadow(color: Palette.shadow.opacity(status.isUnlocked ? 0.07 : 0),
                            radius: 12, y: 5)
                    .frame(width: size, height: size)

                Image(systemName: status.isUnlocked ? status.definition.symbol : "lock.fill")
                    .font(.system(size: size * 0.36, weight: .semibold))
                    .foregroundStyle(tint)

            }
            .frame(width: size, height: size)
            // The sweep has to be clipped to the badge, otherwise it parks
            // itself alongside as a stray rectangle once the animation ends.
            .overlay {
                if status.isUnlocked && !reduceMotion {
                    LinearGradient(colors: [.clear,
                                            Color(lightHex: 0x000000, darkHex: 0xFFFFFF).opacity(0.14),
                                            .clear],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                        .frame(width: size, height: size)
                        .offset(x: shine ? size * 1.5 : -size * 1.5)
                        .allowsHitTesting(false)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))

            if showsTier {
                TierPips(tier: status.definition.tier, size: max(4, size * 0.08),
                         isLit: status.isUnlocked)
            }

            if showsTitle {
                Text(status.definition.title)
                    .font(.appCaption)
                    .foregroundStyle(status.isUnlocked ? Palette.textPrimary : Palette.textTertiary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        // Only stretch when the caption is showing (grid layout). In a row the
        // badge must size to its content, otherwise it takes half the width and
        // floats out of line with the icons on neighbouring cards.
        .frame(maxWidth: showsTitle ? .infinity : nil)
        .onAppear {
            guard status.isUnlocked, !reduceMotion else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + Double.random(in: 0.2...0.9)) {
                withAnimation(.easeInOut(duration: 1.1)) { shine = true }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(status.definition.title)
        .accessibilityValue("\(status.definition.tier.title). "
                            + (status.isUnlocked ? "Unlocked" : "Locked. \(status.definition.detail)"))
    }
}

// MARK: - Tier pips

/// An achievement's tier as a ladder of five pips, filled up to its rank.
/// A shape signal, so it reads without colour; the tier's name travels
/// beside it wherever there is room, and always to VoiceOver.
struct TierPips: View {
    let tier: AchievementTier
    var size: CGFloat = 5
    /// Locked achievements show their tier too, but quieter.
    var isLit: Bool = true

    var body: some View {
        HStack(spacing: size * 0.7) {
            ForEach(AchievementTier.allCases) { step in
                let filled = step <= tier
                Circle()
                    .fill(filled ? (isLit ? tier.tint : Palette.textSecondary) : Color.clear)
                    .overlay(Circle().strokeBorder(filled ? Color.clear : Palette.stroke,
                                                   lineWidth: max(0.75, size * 0.18)))
                    .frame(width: size, height: size)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Track picker

/// Picks what the student is preparing for: one of the six cluster exams or
/// one of the two cross-cluster exam types.
///
/// The special exams sit last behind one hairline because they are different
/// kinds of answers from the six cluster categories above them.
struct TrackPicker: View {
    @Binding var selection: StudyTrack
    var showsBlurb: Bool = true
    /// Adds "I haven't decided yet" below the real exams.
    var includesUndecided: Bool = false

    private var tracks: [StudyTrack] {
        StudyTrack.allTracks + (includesUndecided ? [.undecided] : [])
    }

    var body: some View {
        VStack(spacing: 10) {
            ForEach(Array(tracks.enumerated()), id: \.element) { index, track in
                if index == DECACluster.allCases.count || track == .undecided {
                    Divider()
                        .overlay(Palette.stroke)
                        .padding(.vertical, 2)
                }
                Button {
                    guard selection != track else { return }
                    Haptics.select()
                    withAnimation(Motion.snappy) { selection = track }
                } label: {
                    HStack(spacing: 13) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(track.tint.opacity(selection == track ? 0.2 : 0.12))
                                .frame(width: 38, height: 38)
                            Image(systemName: track.symbol)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(track.tint)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(track.pickerTitle)
                                .font(.appCallout.weight(.medium))
                                .foregroundStyle(Palette.textPrimary)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            if showsBlurb {
                                Text(track.blurb)
                                    .font(.appCaption)
                                    .foregroundStyle(Palette.textSecondary)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        Spacer(minLength: 4)
                        Image(systemName: selection == track ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 20))
                            .foregroundStyle(selection == track ? Palette.accent : Palette.strokeStrong)
                    }
                    .padding(14)
                    .frame(minHeight: 58)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(selection == track ? Palette.accentSoft : Palette.card)
                            .shadow(color: Palette.shadow.opacity(selection == track ? 0 : 0.05),
                                    radius: 12, y: 5)
                    )
                    // Same rule as an answer choice: an outline means a state
                    // has been chosen, so only the selected row carries one.
                    .overlay {
                        if selection == track {
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(Palette.accent, lineWidth: 2)
                        }
                    }
                }
                .buttonStyle(PressableButtonStyle(scale: 0.985, haptic: false))
                .accessibilityAddTraits(selection == track ? [.isSelected, .isButton] : .isButton)
            }
        }
    }
}

// MARK: - Goal stepper

struct GoalStepper: View {
    @Binding var goal: Int
    private let presets = [5, 10, 20]

    private var isCustom: Bool { !presets.contains(goal) }

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                ForEach(presets, id: \.self) { value in
                    Button {
                        Haptics.select()
                        withAnimation(Motion.snappy) { goal = value }
                    } label: {
                        VStack(spacing: 2) {
                            Text("\(value)")
                                .font(.numeric(20))
                            Text("per day")
                                .font(.appCaption)
                        }
                        .frame(maxWidth: .infinity)
                        .relaxedFrame(height: 64)
                        // Selected is solid in the text colour with the ground
                        // colour on top; the same inversion `PrimaryButton`
                        // uses, so a chosen option looks like a committed one.
                        .foregroundStyle(goal == value ? Palette.canvas : Palette.textPrimary)
                        .background(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(goal == value ? Palette.textPrimary : Palette.cardSunken)
                        )
                    }
                    .buttonStyle(PressableButtonStyle(haptic: false))
                    .accessibilityLabel("\(value) questions per day")
                    .accessibilityAddTraits(goal == value ? [.isSelected, .isButton] : .isButton)
                }

                Button {
                    Haptics.select()
                    withAnimation(Motion.snappy) { goal = isCustom ? goal : 15 }
                } label: {
                    VStack(spacing: 2) {
                        Text(isCustom ? "\(goal)" : "•••")
                            .font(.numeric(20))
                        Text("custom")
                            .font(.appCaption)
                    }
                    .frame(maxWidth: .infinity)
                    .relaxedFrame(height: 64)
                    .foregroundStyle(isCustom ? Palette.canvas : Palette.textPrimary)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(isCustom ? Palette.textPrimary : Palette.cardSunken)
                    )
                }
                .buttonStyle(PressableButtonStyle(haptic: false))
                .accessibilityLabel("Custom goal")
            }

            if isCustom {
                HStack {
                    Text("Custom goal")
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                    Spacer()
                    AppStepper(value: $goal, in: 1...100, step: 1) {
                        Text("\(goal) questions")
                            .font(.appCallout.weight(.medium))
                            .foregroundStyle(Palette.textPrimary)
                            .monospacedDigit()
                    }
                    .fixedSize()
                }
                .padding(.horizontal, 4)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }
}
