//
//  PrivacyPolicyScreen.swift
//  LCVI DECA Study App
//
//  The privacy notice, readable at any time from Settings ▸ Help and about.
//
//  Same `PrivacyPolicyBody` the acceptance gate uses, so the words a student
//  agreed to on their first launch are the words they find months later.
//

import SwiftUI

struct PrivacyPolicyScreen: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.tileGap) {
                if let accepted = store.settings.acceptedPrivacyAt {
                    PageNote("You accepted this on \(accepted.formatted(date: .long, time: .omitted)).")
                }
                PrivacyPolicyBody(showsSummary: false)
            }
            .scrollOffsetProbe()
            .padding(.horizontal, Metrics.tileGap)
            .padding(.top, Metrics.tileGap)
            .padding(.bottom, 28)
        }
        .reportsScrollOffset()
        .appCanvas()
        .bluePage("Privacy notice")
    }
}
