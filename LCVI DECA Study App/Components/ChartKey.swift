//
//  ChartKey.swift
//  LCVI DECA Study App
//
//  What a chart's marks mean, said in words.
//
//  **The swatch draws the mark, not the colour.** The first version of this
//  drew every item as a filled rounded square, which was wrong the moment a
//  chart used anything but a fill: the calendar marks a part-done day with a
//  *ring* and the key showed a solid blue block, so a student looking at a ring
//  on the 15th had nothing in the key that matched it. A key whose swatches do
//  not look like the marks is a second thing to decode rather than the thing
//  that stops you decoding.
//
//  So `Mark` is the shape as well as the colour, and the calendar passes the
//  same three cases it draws. The Differentiate Without Color glyph rides the
//  swatch exactly as it rides the mark, from the same switch.
//

import SwiftUI

struct ChartKey: View {

    /// How the chart actually draws this thing.
    enum Mark {
        /// A solid disc — a day that met its goal.
        case fill
        /// An outline — a day with some practice on it.
        case ring
        /// A short length of track — the streak running between two days.
        case bar
    }

    struct Item: Identifiable {
        let id = UUID()
        let color: Color
        var mark: Mark = .fill
        /// Drawn on the swatch wherever the chart draws it on the mark.
        var glyph: String? = nil
        let label: String
    }

    let items: [Item]

    var body: some View {
        // A row below the accessibility sizes and a column above them: three
        // labels at 310% cannot share a line, and clipping a key defeats it.
        AdaptiveStack(horizontalSpacing: 14, verticalSpacing: 5) {
            ForEach(items) { item in
                HStack(spacing: 6) {
                    swatch(item)
                    Text(item.label)
                        .font(.appCaption)
                        .foregroundStyle(Palette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func swatch(_ item: Item) -> some View {
        ZStack {
            switch item.mark {
            case .fill:
                Circle().fill(item.color)
                    .frame(width: 11, height: 11)
            case .ring:
                Circle().strokeBorder(item.color, lineWidth: 1.5)
                    .frame(width: 11, height: 11)
            case .bar:
                Capsule().fill(item.color)
                    .frame(width: 13, height: 5)
            }

            if let glyph = item.glyph {
                Image(systemName: glyph)
                    .font(.system(size: 6, weight: .black))
                    .foregroundStyle(Palette.emphasis)
            }
        }
        .frame(width: 13, height: 12)
        .decorative()
    }
}
