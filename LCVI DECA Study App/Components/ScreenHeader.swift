//
//  ScreenHeader.swift
//  LCVI DECA Study App
//
//  Root-tab title using the app's typeface. Pushed screens keep the native
//  navigation bar for standard back-button behaviour.
//

import SwiftUI

struct ScreenHeader<Accessory: View>: View {
    let title: String

    var subtitle: String? = nil

    @ViewBuilder var accessory: () -> Accessory

    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.appPlainTitle)
                    .tracking(-0.9)
                    .foregroundStyle(Palette.textPrimary)
                    .lineLimit(2)
                    .axScale(0.7)
                    .fixedSize(horizontal: false, vertical: true)

                if let subtitle {
                    Text(subtitle)
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 0)
            accessory()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, 2)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

extension ScreenHeader where Accessory == EmptyView {
    init(_ title: String, subtitle: String? = nil) {
        self.init(title: title, subtitle: subtitle) { EmptyView() }
    }
}

extension View {
    /// Hides the system navigation bar on a root tab, which now draws its own
    /// title with `ScreenHeader`. Never apply this to a pushed screen; those
    /// need the bar for the back button.
    func rootScreenChrome() -> some View {
        toolbar(.hidden, for: .navigationBar)
            // Counts this screen as a root tab, against the screen `appCanvas()`
            // already counted. The status bar scrim is a solid slab of canvas
            // drawn at the app root, above everything, so it has to stand down
            // the moment a pushed screen's navigation bar is in front of it —
            // and this is the only marker that tells the two kinds apart.
            .transformPreference(ScreenChromeKey.self) { $0.rootScreens += 1 }
    }
}
