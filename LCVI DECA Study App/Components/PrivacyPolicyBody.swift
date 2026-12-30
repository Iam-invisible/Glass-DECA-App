//
//  PrivacyPolicyBody.swift
//  LCVI DECA Study App
//
//  Shared privacy notice for first-launch consent and Settings.
//

import SwiftUI

struct PrivacyPolicyBody: View {
    /// The gate shows the plain-language summary above the numbered sections;
    /// Settings shows only the notice, since by then it has been read once.
    var showsSummary: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: Metrics.tileGap) {
            if showsSummary { summaryCard }

            VStack(alignment: .leading, spacing: 26) {
                ForEach(PrivacyPolicy.sections) { section in
                    VStack(alignment: .leading, spacing: 9) {
                        Text("\(section.id). \(section.title)")
                            .font(.appHeadline)
                            .foregroundStyle(Palette.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)

                        ForEach(Array(section.blocks.enumerated()), id: \.offset) { _, block in
                            switch block {
                            case let .paragraph(text):
                                words(text)

                            case let .bullets(items):
                                VStack(alignment: .leading, spacing: 6) {
                                    ForEach(items, id: \.self) { item in
                                        HStack(alignment: .top, spacing: 8) {
                                            Text("•")
                                                .font(.appCallout)
                                                .foregroundStyle(Palette.textSecondary)
                                                .decorative()
                                            words(item)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Last updated \(PrivacyPolicy.lastUpdated).")
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)

                    // The notice above is the whole thing, so this is a way to
                    // share it rather than a way to read it; a student showing a
                    // parent or an advisor what the app does with their work.
                    Link(destination: PrivacyPolicy.hostedURL) {
                        HStack(spacing: 6) {
                            Text("Read this online")
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 12, weight: .semibold))
                                .decorative()
                        }
                        .font(.appCallout.weight(.medium))
                        .foregroundStyle(Palette.accent)
                        .hitTarget()
                    }
                    .accessibilityHint("Opens the same notice in your browser, where it can be shared")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .appCard(padding: 20)
        }
    }

    private func words(_ text: String) -> some View {
        Text(text)
            .font(.appCallout)
            .lineSpacing(2)
            .foregroundStyle(Palette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The part a student will actually read. Everything below it is the same
    /// commitments said again at length, which is what a notice has to do.
    private var summaryCard: some View {
        PageSection(title: "The short version") {
            ForEach(Array(PrivacyPolicy.summary.enumerated()), id: \.element) { index, line in
                if index > 0 { RowLine() }
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Palette.card)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(Palette.meterLit))
                        .decorative()
                    Text(line)
                        .font(.appCallout)
                        .foregroundStyle(Palette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 12)
            }
        }
    }
}
