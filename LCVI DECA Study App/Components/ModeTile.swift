//
//  ModeTile.swift
//  LCVI DECA Study App
//
//  Compact study-mode tile. A count marks a direct launch; a chevron marks
//  navigation to another screen.
//

import SwiftUI

struct ModeTile: View {
    let title: String
    let systemImage: String
    /// The icon's colour, and the count's when there is one to show. It no
    /// longer tints the tile itself; see the note on the background.
    var tint: Color = Palette.textPrimary
    /// A live count shown in the corner. `nil` shows a chevron instead —
    /// the tile navigates rather than launches.
    var count: Int? = nil
    /// Uses a full-width horizontal layout for the final unpaired mode.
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
                // Icons and titles distinguish modes; the card stays neutral.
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
                .axLineLimit(1)
                .axScale(0.72)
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
                .axLineLimit(1)
                .axScale(0.72)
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
