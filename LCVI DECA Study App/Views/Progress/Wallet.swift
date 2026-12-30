//
//  Wallet.swift
//  LCVI DECA Study App
//
//  The cards in the wallet: one per earned achievement, shaped and finished
//  like bank cards, and the materials the wallet itself is drawn in.
//

import SwiftUI

/// A card that can be picked up. The id doubles as the matched-geometry key,
/// so a card travels between the deck and the hand.
enum WalletItem: Hashable {
    case ticket
    case achievement(String)
}

enum WalletMetrics {
    /// ISO/IEC 7810 ID-1, the size of every bank card. A badge card that is
    /// not this shape reads as a tile rather than as a card.
    static let cardAspect: CGFloat = 85.60 / 53.98
    /// 3.18mm on an 85.6mm card, scaled to the card's width.
    static let cardRadius: CGFloat = 14
    /// A card sits this much narrower than its pocket on each side, the way
    /// a slot is cut wider than what goes in it.
    static let cardInset: CGFloat = 8
    /// How much of a tucked card shows above the pocket's lip: its top strip,
    /// which carries the badge's name.
    static let cardPeek: CGFloat = 54
    /// How much of a pocket's front shows below its lip. It carries the label.
    static let pocketFace: CGFloat = 38

    /// A card's width for a given overlay width: the column's gutter, then
    /// the pocket's inset.
    static func cardWidth(in width: CGFloat) -> CGFloat {
        max(0, width - 2 * (Metrics.gutter + cardInset))
    }
}

// MARK: - Badge cards

/// What a badge card is made of, by tier. **The ladder is the one real cards
/// use** — blue, navy, graphite, platinum, black — so rarity reads at a glance
/// without game rarity colours, which would sit green beside the correct-answer
/// green and orange beside the streak flame (§5a). Every face is from the
/// palette's blues and its one neutral; platinum and the black card's rim are
/// metal, which is §5a's carve-out for materials.
///
/// **The faces do not change with the colour scheme.** A card is an object,
/// the same one in a dark room and a light one, like the flame. So every
/// contrast here was measured once and holds in both: the ink against the
/// face's lit corner (the lightest point under light text, or the shaded
/// corner under platinum's dark text) is **5.58, 7.32, 8.34, 7.16 and 15.77**,
/// and secondary text at 92% of the ink is at least **5.01**.
enum CardFinish {
    case classic, navy, graphite, platinum, black

    init(_ tier: AchievementTier) {
        switch tier {
        case .common:    self = .classic
        case .uncommon:  self = .navy
        case .rare:      self = .graphite
        case .epic:      self = .platinum
        case .legendary: self = .black
        }
    }

    private static func fixed(_ hex: UInt32) -> Color { Color(lightHex: hex, darkHex: hex) }

    /// The face at its middle. Also what `HandheldCard` lays under a face.
    var face: Color {
        switch self {
        case .classic:  return Self.fixed(0x225D98)
        case .navy:     return Self.fixed(0x0F487C)
        case .graphite: return Self.fixed(0x3D3D3E)
        case .platinum: return Self.fixed(0xC6D3DF)
        case .black:    return Self.fixed(0x05090E)
        }
    }

    /// The top-right corner, where the app's light falls (§5a): the face
    /// mixed 14% toward `sky`, or toward white for platinum.
    var lit: Color { Self.fixed(litHex) }

    private var litHex: UInt32 {
        switch self {
        case .classic:  return 0x2B66A1
        case .navy:     return 0x1A5489
        case .graphite: return 0x424B53
        case .platinum: return 0xCED9E4
        case .black:    return 0x121E2A
        }
    }

    /// The bottom-left corner, the face mixed 22% toward black.
    var shade: Color {
        switch self {
        case .classic:  return Self.fixed(0x1A4877)
        case .navy:     return Self.fixed(0x0C3861)
        case .graphite: return Self.fixed(0x303030)
        case .platinum: return Self.fixed(0x9AA4AE)
        case .black:    return Self.fixed(0x040709)
        }
    }

    var inkIsDark: Bool { self == .platinum }

    var ink: Color { Self.fixed(inkHex) }

    private var inkHex: UInt32 { inkIsDark ? 0x0B1726 : 0xF4F8FC }

    /// The tier label, the detail line and the back's labels. 92% of the ink
    /// rather than 85%, which left the Classic face 4.54 before any gloss
    /// and no room for one.
    var secondaryInk: Color { ink.opacity(Self.secondaryAlpha) }

    private static let secondaryAlpha = 0.92

    /// The face under the ink at its worst, for the gloss cap: the lit corner
    /// under pale text, which white can only take closer to it.
    var readingGround: Color { lit }

    /// Engraving drawn in the ink's opposite, so it pushes the face away from
    /// the text rather than toward it — the ticket band's rule (§6).
    var engraving: Color { inkIsDark ? .white.opacity(0.30) : .black.opacity(0.14) }

    /// Raised lettering: a dark lip under pale letters, a light one under dark.
    var emboss: Color { inkIsDark ? .white.opacity(0.55) : .black.opacity(0.45) }

    var hasMetalRim: Bool { self == .black }

    /// Capped for the weakest text on the face, the secondary ink as it lands
    /// on the lit corner, since the band sits over the tier label at rest.
    /// Capped for full ink, the Common card's tier label read 4.09 in the
    /// hand. Measured: Classic now takes 0.05 of white in both schemes, and
    /// in light mode Navy 0.15 and Graphite 0.176; everything else keeps the
    /// standard peaks.
    var gloss: GlossLight.Peaks {
        GlossLight.peaks(keeping: Self.fixed(Self.composite(inkHex, alpha: Self.secondaryAlpha, over: litHex)),
                         readableOn: readingGround)
    }

    /// `top` at `alpha` over `bottom`, per sRGB channel, the way the text is
    /// composited on screen.
    private static func composite(_ top: UInt32, alpha: Double, over bottom: UInt32) -> UInt32 {
        func channel(_ shift: UInt32) -> UInt32 {
            let upper = Double((top >> shift) & 0xFF)
            let lower = Double((bottom >> shift) & 0xFF)
            return UInt32((upper * alpha + lower * (1 - alpha)).rounded()) << shift
        }
        return channel(16) | channel(8) | channel(0)
    }
}

/// The face's material: a lit diagonal, fine engraving seeded by the badge,
/// a lit top edge, and a metal rim on the black card.
///
/// **The top edge is what keeps the darkest cards on the leather.** The black
/// face sits only 1.28:1 from the pocket's brown, so its fill alone would
/// leave a dark card in a dark slot. A card edge catching the light is what
/// shows it in a real wallet too, and it costs no text any contrast.
struct CardSurface: View {
    let finish: CardFinish
    let seed: UInt64

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: WalletMetrics.cardRadius, style: .continuous)
        LinearGradient(colors: [finish.lit, finish.face, finish.shade],
                       startPoint: .topTrailing, endPoint: .bottomLeading)
            .overlay {
                Canvas { ctx, size in
                    var rng = SplitMix64(seed: seed ^ 0x6361_7264)
                    let lines = 11
                    let amplitude = size.height * 0.10
                    let wavelength = size.width * (0.7 + Double(rng.next() % 100) / 300)
                    let drift = Double(rng.next() % 628) / 100
                    for index in 0..<lines {
                        let base = size.height * (0.30 + 0.70 * CGFloat(index) / CGFloat(lines))
                        var path = Path()
                        var x: CGFloat = 0
                        path.move(to: CGPoint(x: 0, y: base + amplitude * sin(drift + Double(index) * 0.4)))
                        while x <= size.width {
                            x += 4
                            path.addLine(to: CGPoint(
                                x: x,
                                y: base + amplitude * sin(2 * .pi * Double(x) / wavelength + drift + Double(index) * 0.4)))
                        }
                        ctx.stroke(path, with: .color(finish.engraving), lineWidth: 0.5)
                    }
                }
            }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(stops: [.init(color: .white.opacity(0.38), location: 0),
                                           .init(color: .white.opacity(0.06), location: 0.22),
                                           .init(color: .clear, location: 0.5)],
                                   startPoint: .top, endPoint: .bottom),
                    lineWidth: 1)
            }
            .overlay {
                if finish.hasMetalRim {
                    shape.strokeBorder(AngularGradient(gradient: MetalTone.coin.ramp, center: .center),
                                       lineWidth: 1.6)
                }
            }
            .clipShape(shape)
            .accessibilityHidden(true)
    }
}

/// The contact plate every real card carries, in metal.
struct CardChip: View {
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        shape
            .fill(LinearGradient(colors: [Color(lightHex: 0xE4EFF8, darkHex: 0xE4EFF8),
                                          Color(lightHex: 0xA3BED7, darkHex: 0xA3BED7),
                                          Color(lightHex: 0x6F90B0, darkHex: 0x6F90B0),
                                          Color(lightHex: 0xC6DAEC, darkHex: 0xC6DAEC)],
                                 startPoint: .topTrailing, endPoint: .bottomLeading))
            .overlay {
                Canvas { ctx, size in
                    let ink = GraphicsContext.Shading.color(Color(lightHex: 0x3D5A78, darkHex: 0x3D5A78).opacity(0.7))
                    var p = Path()
                    p.move(to: CGPoint(x: 0, y: size.height * 0.34))
                    p.addLine(to: CGPoint(x: size.width, y: size.height * 0.34))
                    p.move(to: CGPoint(x: 0, y: size.height * 0.66))
                    p.addLine(to: CGPoint(x: size.width, y: size.height * 0.66))
                    p.move(to: CGPoint(x: size.width * 0.36, y: 0))
                    p.addLine(to: CGPoint(x: size.width * 0.36, y: size.height))
                    p.move(to: CGPoint(x: size.width * 0.64, y: 0))
                    p.addLine(to: CGPoint(x: size.width * 0.64, y: size.height))
                    ctx.stroke(p, with: ink, lineWidth: 0.8)
                }
                .clipShape(shape)
            }
            .overlay(shape.strokeBorder(Color.black.opacity(0.28), lineWidth: 0.5))
            .frame(width: 42, height: 32)
            .accessibilityHidden(true)
    }
}

extension AchievementDefinition {
    /// A stable seed from the code, never `hashValue` (§8.35), so a badge
    /// carries the same engraving every launch.
    var cardSeed: UInt64 {
        code.unicodeScalars.reduce(UInt64(0xcbf2_9ce4_8422_2325)) { ($0 ^ UInt64($1.value)) &* 0x100_0000_01b3 }
    }
}

/// The front of a badge card: the badge's glyph and name across the top strip
/// (the part that shows in a pocket), the tier where a card's issuer sits, a
/// chip, and the earned month where the expiry date goes.
struct BadgeCardFace: View {
    let status: AchievementStatus
    let width: CGFloat

    private var def: AchievementDefinition { status.definition }
    private var finish: CardFinish { CardFinish(def.tier) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // One row up to the top of the standard range, which is what a
            // pocket's peek shows. At the accessibility sizes the cards are
            // listed whole rather than tucked, so the name wraps and the tier
            // takes a line of its own instead of truncating the name (§5b).
            AXGate { isAX in
                if isAX {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline, spacing: 9) {
                            glyph
                            Text(def.title)
                                .font(.appHeadline)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        tierLabel
                    }
                } else {
                    HStack(spacing: 9) {
                        glyph
                        Text(def.title)
                            .font(.appHeadline)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        Spacer(minLength: 8)
                        tierLabel
                    }
                }
            }
            Spacer(minLength: 10)
            CardChip()
            Spacer(minLength: 10)
            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(def.detail)
                        .font(.appCaption)
                        .foregroundStyle(finish.secondaryInk)
                        .axLineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    if let earned = status.unlockedAt {
                        Text("EARNED  \(Self.monthYear.string(from: earned))")
                            .font(.numeric(13, weight: .semibold))
                            .tracking(1.6)
                            .shadow(color: finish.emboss, radius: 0, x: 0, y: 1)
                    }
                }
                Spacer(minLength: 8)
                CardPips(tier: def.tier, ink: finish.ink)
            }
        }
        .foregroundStyle(finish.ink)
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(width: width)
        .relaxedFrame(height: width / WalletMetrics.cardAspect, alignment: .topLeading)
        .background(CardSurface(finish: finish, seed: def.cardSeed))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(def.title). \(def.tier.title). \(def.detail)")
    }

    private var glyph: some View {
        Image(systemName: def.symbol)
            .font(.system(size: 16, weight: .semibold))
            .frame(width: 22)
            .decorative()
    }

    private var tierLabel: some View {
        Text(def.tier.title.uppercased())
            .font(.appCaptionBold)
            .tracking(1.2)
            .foregroundStyle(finish.secondaryInk)
    }

    /// Month and year as a card prints its expiry, in any locale.
    static let monthYear: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "MM/yy"
        return f
    }()
}

/// The back: a magnetic stripe, then the facts about the badge.
struct BadgeCardBack: View {
    let status: AchievementStatus
    let width: CGFloat

    private var def: AchievementDefinition { status.definition }
    private var finish: CardFinish { CardFinish(def.tier) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Rectangle()
                .fill(Color(lightHex: 0x06090D, darkHex: 0x06090D))
                .frame(height: 30)
                .padding(.top, 16)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                Text(def.title)
                    .font(.appHeadline)
                    .fixedSize(horizontal: false, vertical: true)
                Text(def.detail)
                    .font(.appCaption)
                    .foregroundStyle(finish.secondaryInk)
                    .axLineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                // No coin figure: this is a card the student holds, so it read
                // as what they were paid, and it was today's rate instead. A
                // 1.0 badge paid 25, and one granted by a promo code paid none.
                HStack(alignment: .top, spacing: 18) {
                    fact("Tier", def.tier.title)
                    if let date = status.unlockedAt {
                        fact("Earned", date.formatted(.dateTime.day().month(.abbreviated).year()))
                    }
                }
                .padding(.top, 2)
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 14)
        }
        .foregroundStyle(finish.ink)
        .frame(width: width)
        .relaxedFrame(height: width / WalletMetrics.cardAspect, alignment: .topLeading)
        .background(CardSurface(finish: finish, seed: def.cardSeed ^ 0xB4C3))
    }

    private func fact(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.appCaption)
                .foregroundStyle(finish.secondaryInk)
            Text(value)
                .font(.appCallout.weight(.semibold))
        }
        .accessibilityElement(children: .combine)
    }
}

/// The five-pip tier ladder in the card's own ink. `TierPips` draws in the
/// tier's tint, which is the accent or `emphasis` — a blue on a blue card.
struct CardPips: View {
    let tier: AchievementTier
    let ink: Color

    var body: some View {
        HStack(spacing: 4) {
            ForEach(AchievementTier.allCases) { step in
                Circle()
                    .fill(step <= tier ? ink : Color.clear)
                    .overlay(Circle().strokeBorder(ink.opacity(step <= tier ? 0 : 0.5), lineWidth: 1))
                    .frame(width: 6, height: 6)
            }
        }
        .accessibilityHidden(true)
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

/// The wallet a new badge drops into (`WalletStowScene`), in the same cobalt
/// as the panel its card is found on afterwards.
struct WalletBody: View {
    var body: some View {
        Palette.heroGradient
            .accessibilityHidden(true)
    }
}

/// The front panel a card is tucked behind. Its lip casts a shadow up onto the
/// card above it, which is what sets the card inside.
struct WalletPocketFront: View {
    let label: String
    let height: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        ZStack(alignment: .topLeading) {
            shape.fill(Palette.heroPocket)
            shape.strokeBorder(LinearGradient(stops: [.init(color: .white.opacity(0.3), location: 0),
                                                      .init(color: .clear, location: 0.1)],
                                              startPoint: .top, endPoint: .bottom),
                               lineWidth: 1)
            Text(label)
                .font(.appCallout)
                .foregroundStyle(.white)
                .padding(.horizontal, 20)
                .padding(.top, 13)
        }
        .frame(height: height)
        .compositingGroup()
        .shadow(color: .black.opacity(0.4), radius: 6, x: 0, y: -3)
    }
}
