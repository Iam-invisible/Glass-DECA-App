//
//  AccessibilityView.swift
//  LCVI DECA Study App
//
//  The accessibility switches, and an honest account of the ones Glass does
//  not own.
//
//  The §5b pass made this app answer six iOS settings. What it never did was
//  tell a student that, or let them turn one on for Glass alone — so the work
//  was invisible, and a student who wanted calmer motion in one study app had
//  to change their whole phone to get it.
//
//  This screen is in two halves, and the split is the point:
//
//  **Yours** — five things Glass can change by itself, each a plain switch.
//  **Following from iOS** — the live state of the system settings Glass
//  honours, read every time the screen draws.
//
//  The second half is deliberately read-only. Reduce Motion, Increase Contrast
//  and Bold Text are statements a person made about *themselves*, in the place
//  iOS keeps them; an app that offered its own copy would be a second source of
//  truth for a fact it does not own, and the copy would be wrong the moment the
//  real one changed. So the switches above add to those settings and can never
//  subtract — `AccessibilityPreferences.swift` resolves them with `or` — and the
//  panel below just says what iOS is telling the app right now.
//

import SwiftUI

struct AccessibilityView: View {
    @EnvironmentObject private var store: AppStore

    // The unresolved system values, read here and nowhere else in the app. Every
    // other reader wants the resolved answer.
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var systemDifferentiateWithoutColor
    @Environment(\.accessibilityReduceTransparency) private var systemReduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.legibilityWeight) private var legibilityWeight
    @Environment(\.dynamicTypeSize) private var typeSize

    private var settings: UserSettings { store.settings }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.sectionSpacing) {
                Text("Everything here is yours alone. Nothing on this screen is sent anywhere, and turning something on here never changes a setting on the rest of your phone.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                textSizeSection
                switchesSection
                systemSection
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.vertical, 14)
        }
        .appCanvas()
        .navigationTitle("Accessibility")
        .toolbar(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: Text size

    private var textSizeSection: some View {
        VStack(alignment: .leading, spacing: Metrics.headerGap) {
            SectionHeader(title: "Text size")
            VStack(alignment: .leading, spacing: 12) {
                AppSegmentedPicker("Text size",
                                   selection: Binding(get: { settings.appTextSize },
                                                      set: { settings.appTextSize = $0 }),
                                   options: AppTextSize.allCases) { $0.title }

                Text(settings.appTextSize.detail)
                    .font(.appCaption)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                // The floor never shrinks anything, and saying so matters: a
                // student whose iOS text is already larger than "Largest" would
                // otherwise expect this to make it smaller.
                Text("This sets the smallest size Glass will use. A larger size set in iOS still wins.")
                    .font(.appCaption)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .appCard()
        }
    }

    // MARK: The switches

    private var switchesSection: some View {
        VStack(alignment: .leading, spacing: Metrics.headerGap) {
            SectionHeader(title: "In Glass")
            VStack(spacing: 14) {
                switchRow(isOn: Binding(get: { settings.prefersReducedMotion },
                                        set: { settings.prefersReducedMotion = $0 }),
                          title: "Reduce motion",
                          detail: "Screens fade instead of travelling, and anything that animates on a loop holds still.")

                Divider().overlay(Palette.stroke)

                switchRow(isOn: Binding(get: { settings.prefersSymbolMarks },
                                        set: { settings.prefersSymbolMarks = $0 }),
                          title: "Mark charts with symbols",
                          detail: "Adds a shape wherever colour carries meaning on its own, like the week chart and the exam question grid. Answers already show a tick or a cross whatever this is set to.")

                Divider().overlay(Palette.stroke)

                switchRow(isOn: Binding(get: { settings.prefersPlainBackground },
                                        set: { settings.prefersPlainBackground = $0 }),
                          title: "Plain background",
                          detail: "Removes the film grain and the soft pools of light behind every screen.")

                Divider().overlay(Palette.stroke)

                switchRow(isOn: Binding(get: { settings.prefersLargerTapTargets },
                                        set: { settings.prefersLargerTapTargets = $0 }),
                          title: "Bigger tap targets",
                          detail: "Grows the small round buttons, like bookmarks and expanders, from 44 points to 56. Nothing moves on the screen; the area that answers a touch gets bigger.")
            }
            .appCard()
        }
    }

    private func switchRow(isOn: Binding<Bool>, title: String, detail: String) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.appCallout)
                    .foregroundStyle(Palette.textPrimary)
                Text(detail)
                    .font(.appCaption)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .tint(Palette.accent)
    }

    // MARK: What iOS is saying

    private var systemSection: some View {
        VStack(alignment: .leading, spacing: Metrics.headerGap) {
            SectionHeader(title: "Following from iOS",
                          subtitle: "Read live. Change these in the iOS Settings app, under Accessibility.")
            VStack(spacing: 12) {
                systemRow("Reduce Motion", on: systemReduceMotion)
                systemRow("Differentiate Without Color", on: systemDifferentiateWithoutColor)
                systemRow("Reduce Transparency", on: systemReduceTransparency)
                systemRow("Increase Contrast", on: contrast == .increased)
                systemRow("Bold Text", on: legibilityWeight == .bold)
                systemRow("Text size", value: typeSize.isAccessibilitySize
                                              ? "An accessibility size"
                                              : "A standard size")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .appCard()
        }
    }

    private func systemRow(_ title: String, on: Bool) -> some View {
        systemRow(title, value: on ? "On" : "Off", isOn: on)
    }

    private func systemRow(_ title: String, value: String, isOn: Bool? = nil) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            // Not a tick and a cross: this panel reports a state, and a cross
            // against "Reduce Motion / Off" would read as something being wrong
            // rather than as something being off.
            Image(systemName: isOn == true ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(isOn == true ? Palette.accent : Palette.textSecondary)
                .decorative()

            Text(title)
                .font(.appFootnote)
                .foregroundStyle(Palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 8)

            Text(value)
                .font(.appCaptionBold)
                .foregroundStyle(Palette.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }
}
