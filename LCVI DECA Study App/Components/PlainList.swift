//
//  PlainList.swift
//  LCVI DECA Study App
//
//  One card of plain rows: a name on the left, one figure on the right.
//

import SwiftUI

/// A small number a row can change where it stands.
struct PlainStepper {
    let value: Binding<Int>
    let range: ClosedRange<Int>
}

struct PlainRow: Identifiable {
    let title: String
    let value: String
    var detail: String? = nil
    /// With one, the row is not a button and `action` never runs.
    var stepper: PlainStepper? = nil
    var isEnabled = true
    /// Drawn in a round well at the start of the row.
    var symbol: String? = nil
    /// Draws the coin at the start of the row, where a symbol would go.
    var isCoins = false
    /// A standing beside the value, 0...1.
    var standing: Double? = nil
    let action: () -> Void

    var id: String { title }
}

/// The line between two rows of a list.
struct RowLine: View {
    var body: some View {
        Rectangle().fill(Palette.stroke).frame(height: 1).decorative()
    }
}

struct PlainList: View {
    var heading: String? = nil
    var note: String? = nil
    let rows: [PlainRow]

    var body: some View {
        PageSection(title: heading, note: note) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                if index > 0 { RowLine() }
                if let stepper = row.stepper {
                    AppStepper(value: stepper.value, in: stepper.range) {
                        HStack(spacing: 12) {
                            if let symbol = row.symbol { IconWell(symbol: symbol) }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.title)
                                    .font(.appBodyMedium)
                                    .foregroundStyle(Palette.textPrimary)
                                Text(row.value)
                                    .font(.appFootnote)
                                    .foregroundStyle(Palette.textSecondary)
                            }
                        }
                    }
                    .padding(.vertical, 11)
                    .frame(minHeight: 60)
                } else {
                    PlainRowButton(row: row)
                }
            }
        }
    }
}

struct PlainRowButton: View {
    let row: PlainRow

    var body: some View {
        Button {
            Haptics.tap()
            row.action()
        } label: {
            AXGate { isAX in
                HStack(spacing: 12) {
                    if row.isCoins, !isAX {
                        CoinFace(size: 40)
                    } else if let symbol = row.symbol, !isAX {
                        IconWell(symbol: symbol)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        AdaptiveStack(horizontalSpacing: 10, verticalSpacing: 4) {
                            Text(row.title)
                                .font(.appBodyMedium)
                                .foregroundStyle(Palette.textPrimary)
                            if !isAX { Spacer(minLength: 0) }
                            if let standing = row.standing { StandingChip(score: standing) }
                            if !row.value.isEmpty {
                                Text(row.value)
                                    .font(.appCallout)
                                    .monospacedDigit()
                                    .foregroundStyle(Palette.textSecondary)
                            }
                        }
                        if let detail = row.detail {
                            Text(detail)
                                .font(.appFootnote)
                                .foregroundStyle(Palette.textSecondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if row.isEnabled {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Palette.textTertiary)
                            .decorative()
                    }
                }
                .multilineTextAlignment(.leading)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
                .contentShape(Rectangle())
            }
        }
        .buttonStyle(PressableButtonStyle(scale: 0.985, haptic: false))
        .disabled(!row.isEnabled)
        .accessibilityElement(children: .combine)
    }
}
