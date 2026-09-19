//
//  CardHeading.swift
//  LCVI DECA Study App
//
//  A heading one level below `SectionHeader`.
//
//  Progress ran nine `SectionHeader`s down a single column, all at
//  `appSectionTitle` (24), with nothing above them to group by. Nine headings
//  of equal weight is the same as none: the eye has no way to tell a part of
//  the page from the whole of it.
//
//  This is the second level that lets a screen say "these four cards are one
//  section". It sets the serif at `appTileTitle` (19) — the size the type
//  ladder already reserves for "titles inside a card or tile", and the size
//  `CompetitionStrip` already sets an event code at — so no new type role was
//  invented for it.
//
//  **It deliberately takes the same four parameters as `SectionHeader`**
//  (`CoreComponents.swift`), in the same order, so the two are interchangeable
//  at a call site and nobody has to learn a second API to move a heading up or
//  down a level.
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
                    // `textSecondary`, not `textTertiary`: §5b measured the
                    // tertiary role at 2.71:1 on a card, which fails 4.5 at the
                    // *default* setting. A caption that explains what a card is
                    // counting is not decoration.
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
