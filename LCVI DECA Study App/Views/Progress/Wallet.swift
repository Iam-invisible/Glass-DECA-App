//
//  Wallet.swift
//  LCVI DECA Study App
//
//  What the profile ticket goes into on a swipe down: a stack of passes,
//  the ticket on top and one pass per earned achievement beneath it, each
//  showing only its top band until it is pulled out.
//

import SwiftUI

/// A card that can live in the wallet. The id doubles as the
/// matched-geometry key, so a pass travels between its slot and the hand.
enum WalletItem: Hashable {
    case ticket
    case achievement(String)
}

enum WalletMetrics {
    /// Every pass is the same size in the stack, as they are in a real one.
    static let passHeight: CGFloat = 156
    /// How much of each pass shows above the next: its band, which carries
    /// its name.
    static let peek: CGFloat = 64
}

// MARK: - The ticket's pass

/// The ticket as it sits in the wallet: its accent band, which is what shows.
struct TicketPass: View {
    let summary: ProfileSummary

    var body: some View {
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
                .font(.appDisplay(34))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(summary.eventName ?? summary.trackTitle)
                .font(.appFootnote)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        // Page ink on a filled accent, which every theme is measured to clear.
        .foregroundStyle(Palette.canvas)
        .padding(.horizontal, 18)
        .padding(.top, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: WalletMetrics.passHeight, alignment: .top)
        // The same engraved band the ticket carries, so nothing appears or
        // vanishes as the card travels between the hand and this slot.
        .background(
            TicketBand(symbol: summary.trackSymbol, seed: summary.barcodeSeed)
                .clipShape(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous))
                .background(
                    RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                        .fill(Palette.accent)
                        .shadow(color: Palette.shadow.opacity(0.12), radius: 10, y: -2)
                )
        )
        .accessibilityHidden(true)
    }
}

// MARK: - Achievement passes

/// The face of an achievement pass. The band on top is what shows in the
/// stack, so it carries the name, the tier and the pips; the body below it
/// is what a pulled-out pass shows.
struct AchievementPassFront: View {
    let status: AchievementStatus
    let large: Bool

    private var def: AchievementDefinition { status.definition }

    var body: some View {
        VStack(spacing: 0) {
            band
            if large {
                VStack(spacing: 12) {
                    AchievementBadge(status: status, size: 92, showsTitle: false)
                    Text(def.detail)
                        .font(.appCallout)
                        .foregroundStyle(Palette.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    if let date = status.unlockedAt {
                        Text("Earned \(date.formatted(.dateTime.day().month(.abbreviated).year()))")
                            .font(.appFootnote)
                            .foregroundStyle(Palette.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 20)
                .padding(.vertical, 22)
            } else {
                HStack(spacing: 12) {
                    AchievementBadge(status: status, size: 50, showsTitle: false)
                    Text(def.detail)
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                        .lineLimit(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(def.title). \(def.tier.title). \(def.detail)")
    }

    private var band: some View {
        HStack(spacing: 10) {
            Image(systemName: def.symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(def.tier.tint)
                .frame(width: 24)
                .decorative()
            VStack(alignment: .leading, spacing: 1) {
                Text(def.title)
                    .font(.appHeadline)
                    .foregroundStyle(Palette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(def.tier.title)
                    .font(.appCaption)
                    .foregroundStyle(Palette.textSecondary)
            }
            Spacer(minLength: 8)
            TierPips(tier: def.tier, size: 6)
        }
        .padding(.horizontal, 16)
        .frame(height: WalletMetrics.peek)
        .frame(maxWidth: .infinity)
        .background(def.tier.softTint)
    }
}

/// A pulled-out achievement pass: the same card the ticket is, with the
/// facts about the achievement on its back.
struct AchievementPassCard: View {
    let status: AchievementStatus
    var interactive: Bool = true
    var onSwipeDown: () -> Void

    private var def: AchievementDefinition { status.definition }

    var body: some View {
        HandheldCard(shape: AnyShape(RoundedRectangle(cornerRadius: Metrics.cardRadius,
                                                      style: .continuous)),
                     interactive: interactive,
                     onSwipeDown: onSwipeDown,
                     swipeDownLabel: "Put back in wallet") {
            AchievementPassFront(status: status, large: true)
        } back: {
            back
        }
    }

    private var back: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("ABOUT THIS ACHIEVEMENT")
                .font(.appCaptionBold)
                .tracking(1.4)
                .foregroundStyle(Palette.textSecondary)
            Text(def.title)
                .font(.appTitle)
                .foregroundStyle(Palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            fact("How to earn it", def.detail)
            fact("Tier", def.tier.title)
            fact("Coins", "\(CoinRate.achievement(def.tier))")
            if let date = status.unlockedAt {
                fact("Earned", date.formatted(.dateTime.day().month(.wide).year()))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
    }

    private func fact(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.appCaption)
                .foregroundStyle(Palette.textSecondary)
            Text(value)
                .font(.appBodyMedium)
                .foregroundStyle(Palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
