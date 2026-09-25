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
            VStack(alignment: .leading, spacing: Metrics.sectionSpacing) {
                Text("These choices stay on this phone and apply only to Glass. They do not change your iOS settings.")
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

                // The selected option describes how its minimum size works.
                Text(settings.appTextSize.detail)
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
                          detail: "Uses fades instead of sliding transitions. Looped animations remain still.")

                Divider().overlay(Palette.stroke)

                switchRow(isOn: Binding(get: { settings.prefersSymbolMarks },
                                        set: { settings.prefersSymbolMarks = $0 }),
                          // The cluster exam's grid is the only thing that reads
                          // this. The calendar and its key draw shapes whatever
                          // it says, so the copy must not promise them.
                          title: "Mark the exam grid with symbols",
                          detail: "Adds a flag or a checkmark to flagged and answered questions in the cluster exam's grid, so colour is not the only cue. Charts and answer choices always use shapes.")

                Divider().overlay(Palette.stroke)

                switchRow(isOn: Binding(get: { settings.prefersPlainBackground },
                                        set: { settings.prefersPlainBackground = $0 }),
                          title: "Plain background",
                          detail: "Removes the grain and background glow.")

                Divider().overlay(Palette.stroke)

                switchRow(isOn: Binding(get: { settings.prefersLargerTapTargets },
                                        set: { settings.prefersLargerTapTargets = $0 }),
                          title: "Bigger tap targets",
                          detail: "Expands small controls from 44 to 56 points without changing their layout.")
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
            // Use a neutral status dot because this section reports settings,
            // not success or failure.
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
