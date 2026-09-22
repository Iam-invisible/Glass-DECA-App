//
//  CardHeading.swift
//  LCVI DECA Study App
//
//  Secondary section heading with the same call-site shape as `SectionHeader`.
//

import SwiftUI

struct CardHeading: View {
    let title: String
    var caption: String? = nil
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.appTileTitle)
                    .foregroundStyle(Palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                if let caption {
                    // Explanatory captions need the higher-contrast secondary role.
                    Text(caption)
                        .font(.appCaption)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 8)

            if let actionTitle, let action {
                Button {
                    Haptics.tap()
                    action()
                } label: {
                    Text(actionTitle)
                        .font(.appFootnote.weight(.semibold))
                        .foregroundStyle(Palette.accent)
                        .hitTarget(34)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // Combining swallows a button, so the heading is only one element when
        // it has nothing to tap. With an action, the title carries the header
        // trait and the control stays reachable on its own.
        .accessibilityElement(children: action == nil ? .combine : .contain)
        .accessibilityAddTraits(action == nil ? .isHeader : [])
    }
}
