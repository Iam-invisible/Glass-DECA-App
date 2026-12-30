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
    let action: () -> Void

    var id: String { title }
}

struct PlainList: View {
    var heading: String? = nil
    let rows: [PlainRow]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let heading {
                Text(heading)
                    .font(.appCallout)
                    .foregroundStyle(Palette.textSecondary)
                    .padding(.top, 4)
                    .padding(.bottom, 4)
                    .accessibilityAddTraits(.isHeader)
            }
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                if index > 0 {
                    // Not `stroke`: that is 1.1:1 on this fill in dark mode.
                    Rectangle().fill(Palette.strokeStrong.opacity(0.5)).frame(height: 1).decorative()
                }
                if let stepper = row.stepper {
                    AppStepper(value: stepper.value, in: stepper.range) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.title)
                                .font(.appBodyMedium)
                                .foregroundStyle(Palette.textPrimary)
                            Text(row.value)
                                .font(.appFootnote)
                                .foregroundStyle(Palette.textSecondary)
                        }
                    }
                    .padding(.vertical, 12)
                    .frame(minHeight: 60)
                } else {
                    button(row)
                }
            }
        }
        .padding(.horizontal, 6)
        .appCard(fill: Palette.cardRaised)
    }

    private func button(_ row: PlainRow) -> some View {
        Button {
            Haptics.tap()
            row.action()
        } label: {
            AXGate { isAX in
                VStack(alignment: .leading, spacing: 4) {
                    AdaptiveStack(horizontalSpacing: 12, verticalSpacing: 2) {
                        Text(row.title)
                            .font(.appBodyMedium)
                            .foregroundStyle(Palette.textPrimary)
                        if !isAX { Spacer(minLength: 0) }
                        if !row.value.isEmpty {
                            Text(row.value)
                                .font(.appBody)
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
                .multilineTextAlignment(.leading)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
                .contentShape(Rectangle())
            }
        }
        .buttonStyle(PressableButtonStyle(scale: 0.985, haptic: false))
        .disabled(!row.isEnabled)
        .accessibilityElement(children: .combine)
    }
}
