//
//  Wallet.swift
//  LCVI DECA Study App
//
//  The cards in the wallet: one per earned achievement, the size of a bank card
//  and set the way the rest of the app is, and the wallet itself.
//

import SwiftUI

/// A card that can be picked up. The id doubles as the matched-geometry key,
/// so a card travels between the deck and the hand.
enum WalletItem: Hashable {
    case ticket
    case achievement(String)
}

enum WalletMetrics {
    /// ISO/IEC 7810 ID-1, the size of every bank card, which is what makes a
    /// badge read as a card rather than as a tile.
    static let cardAspect: CGFloat = 85.60 / 53.98
    static let cardRadius: CGFloat = 24
    /// A card sits this much narrower than its pocket on each side, the way
    /// a slot is cut wider than what goes in it.
    static let cardInset: CGFloat = 8
    /// How much of a tucked card shows above the pocket's lip: its top strip,
    /// which carries the tier.
    static let cardPeek: CGFloat = 58
    /// How much of a pocket's front shows below its lip.
    static let pocketFace: CGFloat = 38

    /// A card's width for a given overlay width: the column's gutter, then
    /// the pocket's inset.
    static func cardWidth(in width: CGFloat) -> CGFloat {
        max(0, width - 2 * (Metrics.gutter + cardInset))
    }
}

// MARK: - Badge cards

/// What a badge card is made of, by tier: **the app's own blue, from its
/// palest to its darkest**, so a rarer badge is a darker card. It is the same
/// run of tones as the deck on Today, and it follows the theme with it. Game
/// rarity colours were ruled out because green and orange already mean correct
/// and a streak (§5a).
///
/// A face is the same in light and dark, because a card is an object. Measured
/// on Classic at the lit corner, where text has the least contrast, the ink
/// reads **12.5, 8.9, 5.1, 6.7 and 10.7**.
enum CardFinish {
    case pale, sky, cobalt, deep, midnight

    init(_ tier: AchievementTier) {
        switch tier {
        case .common:    self = .pale
        case .uncommon:  self = .sky
        case .rare:      self = .cobalt
        case .epic:      self = .deep
        case .legendary: self = .midnight
        }
    }

    private static func fixed(_ hex: UInt32) -> Color {
        Color(lightHex: themed(hex), darkHex: themed(hex))
    }

    /// The face at its top. Also what `HandheldCard` lays under a face.
    var face: Color {
        switch self {
        case .pale:     return Self.fixed(0xDCE7FF)
        case .sky:      return Self.fixed(0x9DBBFF)
        case .cobalt:   return Self.fixed(0x1B57E6)
        case .deep:     return Self.fixed(0x0E3DBE)
        case .midnight: return Self.fixed(0x061B63)
        }
    }

    private var foot: Color {
        switch self {
        case .pale:     return Self.fixed(0xBDD2FF)
        case .sky:      return Self.fixed(0x7CA3FB)
        case .cobalt:   return Self.fixed(0x0E3DBE)
        case .deep:     return Self.fixed(0x061B63)
        case .midnight: return Self.fixed(0x020A2E)
        }
    }

    var gradient: LinearGradient {
        LinearGradient(colors: [face, foot], startPoint: .top, endPoint: .bottom)
    }

    var inkIsDark: Bool { self == .pale || self == .sky }

    var ink: Color { inkIsDark ? Self.fixed(0x020A2E) : .white }

    /// The second tone of a large figure, and the band on the logo.
    var quiet: Color { inkIsDark ? Self.fixed(0x0E3DBE) : Self.fixed(0xA9C4FF) }

    /// The soft light at the top right, at the strength it is drawn.
    static let glow = 0.25

    /// The strongest gloss that leaves the ink readable where the glow is
    /// brightest.
    var gloss: GlossLight.Peaks {
        GlossLight.peaks(keeping: ink, readableOn: Self.mixed(face, Palette.heroGlow, Self.glow))
    }

    private static func mixed(_ a: Color, _ b: Color, _ t: Double) -> Color {
        func parts(_ color: Color) -> [Double] {
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, alpha: CGFloat = 0
            UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &alpha)
            return [Double(r), Double(g), Double(b)]
        }
        let mix = zip(parts(a), parts(b)).map { $0 * (1 - t) + $1 * t }
        return Color(red: mix[0], green: mix[1], blue: mix[2])
    }
}

/// The face's material: its two tones, the hero's glow at the top right, and a
/// lit top edge, which is what keeps a card apart from the one behind it and
/// from the blue it lies on.
struct CardSurface: View {
    let finish: CardFinish

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: WalletMetrics.cardRadius, style: .continuous)
        shape.fill(finish.gradient)
            .overlay {
                EllipticalGradient(colors: [Palette.heroGlow.opacity(CardFinish.glow), Palette.heroGlow.opacity(0)],
                                   center: UnitPoint(x: 0.95, y: 0.05),
                                   startRadiusFraction: 0,
                                   endRadiusFraction: 0.75)
                    .clipShape(shape)
            }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(stops: [.init(color: .white.opacity(finish.inkIsDark ? 0.8 : 0.42), location: 0),
                                           .init(color: .white.opacity(0.08), location: 0.35),
                                           .init(color: .clear, location: 0.7)],
                                   startPoint: .top, endPoint: .bottom),
                    lineWidth: 1)
            }
            .overlay {
                // The rarest card is the only one with a light all the way
                // round it.
                if finish == .midnight {
                    shape.strokeBorder(LinearGradient(colors: [Palette.heroText, Palette.heroGlow],
                                                      startPoint: .top, endPoint: .bottom),
                                       lineWidth: 1.5)
                }
            }
            .accessibilityHidden(true)
    }
}

extension AchievementDefinition {
    /// "5,000 questions answered" as its figure and what it counts, so a card
    /// can set the figure large. Nil for a title that has no figure first.
    var leadingFigure: (value: String, unit: String, rest: String)? {
        guard title.first?.isNumber == true, let space = title.firstIndex(of: " ") else { return nil }
        let head = title[..<space]
        let digits = head.prefix { $0.isNumber || $0 == "," }
        var unit = String(head.dropFirst(digits.count))
        var rest = String(title[title.index(after: space)...])
        // "7-day streak" is 7, then "day streak".
        if unit.hasPrefix("-") {
            rest = "\(unit.dropFirst()) \(rest)"
            unit = ""
        }
        return (String(digits), unit, rest)
    }
}

/// A badge's symbol in a round well in its tier's finish.
struct TierWell: View {
    let tier: AchievementTier
    let symbol: String
    var size: CGFloat = 44

    var body: some View {
        let finish = CardFinish(tier)
        Image(systemName: symbol)
            .font(.system(size: size * 0.38, weight: .medium))
            .foregroundStyle(finish.ink)
            .frame(width: size, height: size)
            .background(Circle().fill(finish.gradient))
            .overlay {
                if finish == .midnight {
                    Circle().strokeBorder(Palette.heroGlow, lineWidth: 1.5)
                }
            }
            .decorative()
    }
}

/// The front of a badge card, laid out the way every card in the app is: what
/// it is along the top, the figure large under it, and a row of blocks at the
/// foot, here for the tier.
struct BadgeCardFace: View {
    let status: AchievementStatus
    let width: CGFloat

    private var def: AchievementDefinition { status.definition }
    private var finish: CardFinish { CardFinish(def.tier) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: def.symbol)
                    .font(.system(size: 15, weight: .medium))
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(finish.ink.opacity(finish.inkIsDark ? 0.08 : 0.16)))
                    .decorative()
                Text(def.tier.title)
                    .font(.appBodyMedium)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 8)
                GlassLogo(height: 30, ink: finish.ink, quiet: finish.quiet)
            }
            Spacer(minLength: 8)
            if let figure = def.leadingFigure {
                TwoTone(value: figure.value, unit: figure.unit, size: width * 0.19,
                        ink: finish.ink, quiet: finish.quiet, weight: .regular)
                    .padding(.leading, -2)
                foot(figure.rest)
            } else {
                Text(def.title)
                    .font(.appSans(width * 0.088, weight: .medium))
                    .tracking(-0.9)
                    .axLineLimit(2)
                    .minimumScaleFactor(0.8)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 8)
                foot(nil)
            }
            SegmentBar(total: AchievementTier.allCases.count, done: def.tier.rawValue,
                       lit: finish.ink, unlit: finish.ink.opacity(finish.inkIsDark ? 0.18 : 0.26), height: 5)
                .padding(.top, 12)
        }
        .foregroundStyle(finish.ink)
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .padding(.bottom, 18)
        .frame(width: width)
        .relaxedFrame(height: width / WalletMetrics.cardAspect, alignment: .topLeading)
        .modifier(CardTypeSize())
        .background(CardSurface(finish: finish))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(def.title). \(def.tier.title). \(def.detail)")
    }

    /// What the figure counts, and when the badge was earned.
    private func foot(_ rest: String?) -> some View {
        AdaptiveStack(horizontalSpacing: 10, verticalSpacing: 2, rowAlignment: .firstTextBaseline) {
            if let rest {
                Text(rest)
                    .font(.appBodyMedium)
                    .axLineLimit(1)
                    .axScale(0.7)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let earned = status.unlockedAt {
                Text(earned.formatted(.dateTime.month(.abbreviated).year()))
                    .font(.appFootnote)
                    .axLineLimit(1)
                    .layoutPriority(1)
            }
        }
    }
}

/// A card keeps its size up to the top of the standard text range, so its words
/// stop growing one step above the default. At the accessibility sizes the card
/// grows and so do they.
private struct CardTypeSize: ViewModifier {
    @Environment(\.dynamicTypeSize) private var size

    func body(content: Content) -> some View {
        content.dynamicTypeSize(size.isAccessibilitySize ? size : min(size, .xLarge))
    }
}

/// The back: what the badge was for, then the facts about it as rows.
struct BadgeCardBack: View {
    let status: AchievementStatus
    let width: CGFloat

    private var def: AchievementDefinition { status.definition }
    private var finish: CardFinish { CardFinish(def.tier) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(def.title)
                .font(.appSectionTitle)
                .tracking(-0.4)
                .axLineLimit(1)
                .axScale(0.7)
            Text(def.detail)
                .font(.appFootnote)
                .axLineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
            Spacer(minLength: 8)
            // No coin figure: this is a card the student holds, so it read
            // as what they were paid, and it was today's rate instead. A
            // 1.0 badge paid 25, and one granted by a promo code paid none.
            fact("Tier", def.tier.title)
            if let date = status.unlockedAt {
                fact("Earned", date.formatted(.dateTime.day().month(.abbreviated).year()))
            }
        }
        .foregroundStyle(finish.ink)
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 8)
        .frame(width: width)
        .relaxedFrame(height: width / WalletMetrics.cardAspect, alignment: .topLeading)
        .modifier(CardTypeSize())
        .background(CardSurface(finish: finish))
    }

    private func fact(_ label: String, _ value: String) -> some View {
        VStack(spacing: 0) {
            Rectangle().fill(finish.ink.opacity(finish.inkIsDark ? 0.14 : 0.26)).frame(height: 1).decorative()
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(label)
                    .font(.appCallout)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(value)
                    .font(.appBodyMedium)
            }
            .padding(.vertical, 11)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A pulled-out badge card: the same card the pocket holds, with the facts
/// on its back.
struct AchievementPassCard: View {
    let status: AchievementStatus
    let width: CGFloat
    var interactive: Bool = true
    var turnRequest: Int = 0
    var onSwipeDown: () -> Void

    var body: some View {
        let finish = CardFinish(status.definition.tier)
        HandheldCard(shape: AnyShape(RoundedRectangle(cornerRadius: WalletMetrics.cardRadius,
                                                      style: .continuous)),
                     interactive: interactive,
                     onSwipeDown: onSwipeDown,
                     swipeDownLabel: "Put back in wallet",
                     gloss: finish.gloss,
                     surface: finish.face,
                     turnRequest: turnRequest) {
            BadgeCardFace(status: status, width: width)
        } back: {
            BadgeCardBack(status: status, width: width)
        }
        .frame(width: width)
    }
}

// MARK: - The wallet itself

/// The wallet a new badge drops into (`WalletStowScene`): the dark end of the
/// blue, so it stands off the page behind it.
struct WalletBody: View {
    var body: some View {
        Palette.heroTop
            .accessibilityHidden(true)
    }
}

/// The front panel a card is tucked behind. Its lip casts a shadow up onto the
/// card above it, which is what sets the card inside.
struct WalletPocketFront: View {
    let height: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        ZStack {
            shape.fill(Palette.heroPocket)
            shape.strokeBorder(LinearGradient(stops: [.init(color: .white.opacity(0.3), location: 0),
                                                      .init(color: .clear, location: 0.1)],
                                              startPoint: .top, endPoint: .bottom),
                               lineWidth: 1)
        }
        .frame(height: height)
        .compositingGroup()
        .shadow(color: Palette.heroTop.opacity(0.5), radius: 6, x: 0, y: -3)
    }
}
