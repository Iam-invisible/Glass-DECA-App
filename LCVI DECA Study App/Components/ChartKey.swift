//
//  ChartKey.swift
//  LCVI DECA Study App
//
//  What a chart's colours mean, said in words.
//
//  Progress had two charts carrying three colours each and no key for either.
//  The week chart's bars are green when the day's goal was met, blue when
//  something was answered and grey when nothing was — which nothing on the
//  screen said. The accuracy bars run red / blue / green on thresholds a
//  student cannot see. A colour that has to be learned is not a channel; it is
//  a quiz.
//
//  The swatch carries the same Differentiate Without Color glyph the chart
//  draws, from the same switch, so the key can never describe marks the chart
//  has stopped using — the rule `MockExamRunView`'s navigator legend already
//  works to.
//

import SwiftUI

struct ChartKey: View {
    struct Item: Identifiable {
        let id = UUID()
        let color: Color
        /// Drawn on the swatch only under Differentiate Without Color, and only
        /// where the chart itself draws one.
        var glyph: String? = nil
        let label: String
    }

    let items: [Item]

    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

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

    private func swatch(_ item: Item) -> some View {
        RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(item.color)
            .frame(width: 10, height: 10)
            .overlay {
                if differentiateWithoutColor, let glyph = item.glyph {
                    Image(systemName: glyph)
                        .font(.system(size: 6, weight: .black))
                        .foregroundStyle(Palette.canvas)
                }
            }
            .decorative()
    }
}
