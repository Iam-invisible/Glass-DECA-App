//
//  AccessibilityView.swift
//  LCVI DECA Study App
//
//  App-specific accessibility controls and the current iOS accessibility
//  settings. The iOS section is read-only. Local switches can add to system
//  preferences but cannot disable them.
//

import SwiftUI

struct AccessibilityView: View {
    @EnvironmentObject private var store: AppStore

    // Raw system values for the read-only status section.
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var systemDifferentiateWithoutColor
    @Environment(\.accessibilityReduceTransparency) private var systemReduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.legibilityWeight) private var legibilityWeight
    @Environment(\.dynamicTypeSize) private var typeSize

    private var settings: UserSettings { store.settings }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.tileGap) {
                PageNote("These choices stay on this phone and apply only to Glass. They do not change your iOS settings.")

                textSizeSection
                switchesSection
                systemSection
            }
            .padding(Metrics.tileGap)
        }
        .appCanvas()
        .bluePage("Accessibility")
    }

    // MARK: Text size

    private var textSizeSection: some View {
        PageSection(title: "Text size") {
            VStack(alignment: .leading, spacing: 12) {
                AppSegmentedPicker("Text size",
                                   selection: Binding(get: { settings.appTextSize },
                                                      set: { settings.appTextSize = $0 }),
                                   options: AppTextSize.allCases) { $0.title }

                // The selected option describes how its minimum size works.
                Text(settings.appTextSize.detail)
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 6)
            .padding(.bottom, 14)
        }
    }

    // MARK: The switches

    private var switchesSection: some View {
        PageSection(title: "In Glass") {
            SwitchRow(title: "Reduce motion",
                      detail: "Uses fades instead of sliding transitions. Looped animations remain still.",
                      isOn: Binding(get: { settings.prefersReducedMotion },
                                    set: { settings.prefersReducedMotion = $0 }))
            RowLine()
            // The cluster exam's grid is the only thing that reads this. The
            // calendar and its key draw shapes whatever it says, so the copy
            // must not promise them.
            SwitchRow(title: "Mark the exam grid with symbols",
                      detail: "Adds a flag or a checkmark to flagged and answered questions in the cluster exam's grid, so colour is not the only cue. Charts and answer choices always use shapes.",
                      isOn: Binding(get: { settings.prefersSymbolMarks },
                                    set: { settings.prefersSymbolMarks = $0 }))
            RowLine()
            SwitchRow(title: "Plain background",
                      detail: "Turns off a background from the Shop.",
                      isOn: Binding(get: { settings.prefersPlainBackground },
                                    set: { settings.prefersPlainBackground = $0 }))
            RowLine()
            SwitchRow(title: "Bigger tap targets",
                      detail: "Expands small controls from 44 to 56 points without changing their layout.",
                      isOn: Binding(get: { settings.prefersLargerTapTargets },
                                    set: { settings.prefersLargerTapTargets = $0 }))
        }
    }

    // MARK: What iOS is saying

    private var systemSection: some View {
        PageSection(title: "Following from iOS") {
            Text("Read live. Change these in the iOS Settings app, under Accessibility.")
                .font(.appFootnote)
                .foregroundStyle(Palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 8)
            systemRow("Reduce Motion", on: systemReduceMotion)
            RowLine()
            systemRow("Differentiate Without Color", on: systemDifferentiateWithoutColor)
            RowLine()
            systemRow("Reduce Transparency", on: systemReduceTransparency)
            RowLine()
            systemRow("Increase Contrast", on: contrast == .increased)
            RowLine()
            systemRow("Bold Text", on: legibilityWeight == .bold)
            RowLine()
            systemRow("Text size", value: typeSize.isAccessibilitySize ? "Accessibility size" : "Standard size")
        }
    }

    private func systemRow(_ title: String, on: Bool) -> some View {
        systemRow(title, value: on ? "On" : "Off")
    }

    private func systemRow(_ title: String, value: String) -> some View {
        AdaptiveStack(horizontalSpacing: 10, verticalSpacing: 2) {
            Text(title)
                .font(.appCallout)
                .foregroundStyle(Palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(value)
                .font(.appCallout.weight(.medium))
                .foregroundStyle(Palette.textSecondary)
        }
        .padding(.vertical, 10)
        .frame(minHeight: 48)
        .accessibilityElement(children: .combine)
    }
}
