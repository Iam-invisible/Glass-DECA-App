//
//  ModeTile.swift
//  LCVI DECA Study App
//
//  One way to study, as a compact tinted tile.
//
//  The old IA presented every way to study as a full-width white row-card in
//  a long identical stack, spread across four tabs. Tiles trade that for a
//  two-column garden on one screen: each mode gets a colour, an icon, a serif
//  title and its one live number, so the whole studying surface is visible at
//  a glance and every mode is exactly one tap away.
//
//  A tile either *launches* (count in the corner: questions due, mistakes
//  open) or *leads somewhere* (chevron in the corner: Cluster Exam, Roleplay,
//  Library). The corner glyph is the affordance.
//

import SwiftUI

struct ModeTile: View {
    let title: String
    let systemImage: String
    /// The icon's colour, and the count's when there is one to show. It no
    /// longer tints the tile itself — see the note on the background.
    var tint: Color = Palette.textPrimary
    /// A live count shown in the corner. `nil` shows a chevron instead —
    /// the tile navigates rather than launches.
    var count: Int? = nil
    /// A full-width tile laid out horizontally rather than a grid square.
    /// Used for the row that closes the garden: with an odd number of modes
    /// the last square would sit alone beside a gap, and a banner reads as
    /// deliberate where a stranded square reads as a mistake.
    var isWide: Bool = false
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Group {
                if isWide { wideBody } else { squareBody }
            }
            .padding(15)
            .frame(maxWidth: .infinity, minHeight: isWide ? 66 : 112, alignment: .leading)
            .background(
                // A plain card, not a tinted wash. Six tiles each holding a
                // different colour was the single largest block of colour in
                // the app, and on a palette where colour means something it
                // implied six meanings that do not exist — the modes are not
                // ranked, related or categorised by hue. What tells them apart
                // is the icon and the title, which is what a student reads
                // anyway.
                RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                    .fill(Palette.card)
                    .shadow(color: Palette.shadow.opacity(0.06), radius: 18, y: 8)
            )
            .contentShape(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous))
        }
        .buttonStyle(PressableButtonStyle(haptic: false))
        .accessibilityLabel(count.map { "\(title), \($0)" } ?? title)
    }

    /// The grid square: badge up top, title anchored to the bottom.
    private var squareBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                icon
                Spacer(minLength: 0)
                corner
            }
            Spacer(minLength: 10)
            Text(title)
                .font(.appTileTitle)
                .foregroundStyle(Palette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
    }

    /// The full-width banner: everything on one line, so it reads as a row
    /// rather than a square that grew.
    private var wideBody: some View {
        HStack(spacing: 12) {
            icon
            Text(title)
                .font(.appTileTitle)
                .foregroundStyle(Palette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
            Spacer(minLength: 0)
            corner
        }
    }

    private var icon: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Palette.cardSunken)
                .frame(width: 38, height: 38)
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(tint)
        }
    }

    @ViewBuilder
    private var corner: some View {
        if let count {
            Text("\(count)")
                .font(.numeric(17, weight: .semibold))
                .foregroundStyle(count > 0 ? tint : Palette.textTertiary)
        } else {
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Palette.textTertiary)
        }
    }
}
