//
//  ScreenKit.swift
//  LCVI DECA Study App
//
//  The search field, drawn here because the system's differs between iOS 16
//  and iOS 26.
//

import SwiftUI

// MARK: - Search

/// Borderless search field with a leading magnifier.
struct SearchField: View {
    let placeholder: String
    @Binding var text: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 19, weight: .regular))
                .foregroundStyle(Palette.textTertiary)

            TextField(placeholder, text: $text)
                .font(.appBody)
                .foregroundStyle(Palette.textPrimary)
                .autocorrectionDisabled()
                .submitLabel(.search)

            if !text.isEmpty {
                Button {
                    Haptics.tap()
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(Palette.textTertiary)
                        .hitTarget()
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .frame(minHeight: 44)
    }
}
