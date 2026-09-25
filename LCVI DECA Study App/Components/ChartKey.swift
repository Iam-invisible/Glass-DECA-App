//
//  ChartKey.swift
//  LCVI DECA Study App
//
//  Chart legend whose swatches match the chart's fill, ring and bar marks.
//

import SwiftUI

struct ChartKey: View {

    /// How the chart actually draws this thing.
    enum Mark {
        /// A solid disc; a day that met its goal.
        case fill
        /// An outline; a day with some practice on it.
        case ring
        /// A short length of track; the streak running between two days.
        case bar
    }

    struct Item: Identifiable {
        /// The label, unique within a key, so the rows keep their identity
        /// when the parent's body runs again.
        var id: String { label }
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
