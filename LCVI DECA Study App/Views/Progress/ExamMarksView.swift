//
//  ExamMarksView.swift
//  LCVI DECA Study App
//
//  Every area of the student's exam, the one costing the most first, each a
//  tap from practising it.
//

import SwiftUI

struct ExamMarksView: View {
    let track: StudyTrack
    let onPractise: (ExamAreaStat) -> Void

    @EnvironmentObject private var store: AppStore
    @State private var areas: [ExamAreaStat] = []

    private var judged: [ExamAreaStat] { areas.filter(\.isJudged) }
    private var unknown: [ExamAreaStat] {
        areas.filter { !$0.isJudged }
            .sorted { ($0.weight ?? 0, $1.id) > ($1.weight ?? 0, $0.id) }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Metrics.tileGap) {
                hero

                VStack(spacing: Metrics.tileGap) {
                    if !judged.isEmpty {
                        PageSection(title: "What's costing you marks", note: "Most first") {
                            rows(judged)
                        }
                    }
                    if !unknown.isEmpty {
                        PageSection(title: judged.isEmpty ? "Areas on your exam" : "Not enough answers yet") {
                            rows(unknown)
                        }
                    }
                    PageNote(note)
                }
                .padding(.horizontal, Metrics.tileGap)
            }
            .padding(.bottom, 30)
        }
        .appCanvas()
        .pinnedBar()
        .onAppear { areas = store.sessions.examAreas(track: track) }
        // A practice session started here has just changed the figures.
        .onChange(of: store.fullScreenLayers) { if $0 == 0 { areas = store.sessions.examAreas(track: track) } }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 6) {
            HeroLabel(judged.isEmpty ? track.displayName : "Work on this first")
            if let first = judged.first {
                Text(first.area.name)
                    .font(.appSans(40, weight: .medium))
                    .tracking(-1.2)
                    .foregroundStyle(.white)
                    .lineLimit(3)
                    .minimumScaleFactor(0.6)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                AdaptiveStack(horizontalSpacing: 6, verticalSpacing: 6) {
                    if let weight = first.weight { BlueChip(text: "\(weight) of 100 questions") }
                    BlueChip(text: "\(Int((first.accuracy * 100).rounded()))% right lately")
                    AXGate { if !$0 { Spacer(minLength: 0) } }
                }
                WhiteButton(title: "Practise this", arrow: true) { onPractise(first) }
                    .padding(.horizontal, -8)
                    .padding(.top, 14)
            } else {
                TwoTone.hero("No figures", size: 44)
                Text("Answer \(ExamAreaStat.enough) questions in an area to see how you are doing there.")
                    .font(.appCallout)
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 24)
        .padding(.top, pinnedBarHeight)
        .blueHero(bottom: 26)
    }

    @ViewBuilder
    private func rows(_ stats: [ExamAreaStat]) -> some View {
        ForEach(Array(stats.enumerated()), id: \.element.id) { index, stat in
            if index > 0 { RowLine() }
            PlainRowButton(row: PlainRow(title: stat.area.name,
                                         value: stat.isJudged ? "\(Int((stat.accuracy * 100).rounded()))%" : "",
                                         detail: stat.detail) { onPractise(stat) })
                .accessibilityHint("Practises this area")
        }
    }

    private var note: String {
        guard areas.contains(where: { $0.weight != nil }) else {
            return "Each percentage is your last \(ExamAreaStat.recent) answers in that cluster. DECA Ontario has not published how many questions this exam has in each area."
        }
        return "Each percentage is your last \(ExamAreaStat.recent) answers in that area. The number of questions comes from DECA's 2026–27 exam blueprint. Daily practice gives you more new questions from the areas at the top."
    }
}

extension ExamAreaStat {
    /// Under its name in a list: "21 of 100 exam questions. 16 of 30 right."
    var detail: String {
        let size = weight.map { "\($0) of 100 exam questions" }
        let right = total == 0 ? "Not practised yet" : "\(correct) of \(total) right"
        return [size, right].compactMap { $0 }.joined(separator: ". ")
    }
}
