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

    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var shine = false

    var body: some View {
        VStack(spacing: 7) {
            ZStack {
                // An earned badge wears its tier's finish, the same as its
                // card in the wallet; a locked one is a grey well.
                if status.isUnlocked {
                    TierWell(tier: status.definition.tier, symbol: status.definition.symbol, size: size)
                } else {
                    Circle()
                        .fill(Palette.cardSunken.opacity(0.7))
                        .frame(width: size, height: size)
                    Image(systemName: "lock.fill")
                        .font(.system(size: size * 0.36, weight: .medium))
                        .foregroundStyle(Palette.textTertiary)
                }
            }
            .frame(width: size, height: size)
            // The sweep has to be clipped to the badge, otherwise it parks
            // itself alongside as a stray rectangle once the animation ends.
            .overlay {
                if status.isUnlocked && !reduceMotion {
                    LinearGradient(colors: [.clear,
                                            .white.opacity(0.4),
                                            .clear],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                        .frame(width: size, height: size)
                        .offset(x: shine ? size * 1.5 : -size * 1.5)
                        .allowsHitTesting(false)
                }
            }
            .clipShape(Circle())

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
        PageSection {
            ForEach(Array(tracks.enumerated()), id: \.element) { index, track in
                if index > 0 { RowLine() }
                row(track)
            }
        }
    }

    private func row(_ track: StudyTrack) -> some View {
        let on = selection == track
        return Button {
            guard !on else { return }
            Haptics.select()
            withAnimation(Motion.snappy) { selection = track }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: track.symbol)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(on ? Palette.markFillInk : Palette.textPrimary)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(on ? Palette.markFill : Palette.cardSunken.opacity(0.7)))
                    .decorative()
                VStack(alignment: .leading, spacing: 3) {
                    Text(track.pickerTitle)
                        .font(.appBodyMedium)
                        .foregroundStyle(Palette.textPrimary)
                    if showsBlurb {
                        Text(track.blurb)
                            .font(.appFootnote)
                            .foregroundStyle(Palette.textSecondary)
                    }
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "checkmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(on ? Palette.textPrimary : .clear)
                    .decorative()
            }
            .padding(.vertical, 12)
            .frame(minHeight: 64)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle(scale: 0.985, haptic: false))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
    }
}
