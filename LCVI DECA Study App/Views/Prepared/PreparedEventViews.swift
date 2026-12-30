//
//  PreparedEventViews.swift
//  LCVI DECA Study App
//
//  The outline and checklist for a written entry or a pitch deck, and the list
//  of events that have one.
//

import SwiftUI

// MARK: - List

struct PreparedEventListView: View {
    @EnvironmentObject private var store: AppStore
    @State private var open: PreparedEvent.Kind?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.tileGap) {
                PlainList(rows: PreparedEvent.all.map { guide in
                    let done = guide.checks.filter { store.settings.preparedDoneIDs.contains($0.id) }.count
                    return PlainRow(title: guide.name,
                                    value: done == 0 ? "" : "\(done) of \(guide.checks.count)",
                                    detail: guide.codes.joined(separator: ", ")) { open = guide.kind }
                })
                PreparedSourceNote()
            }
            .padding(Metrics.tileGap)
        }
        .appCanvas()
        .bluePage("Prepared events")
        .navigationDestination(isPresented: Binding(get: { open != nil }, set: { if !$0 { open = nil } })) {
            if let guide = PreparedEvent.all.first(where: { $0.kind == open }) {
                PreparedEventView(guide: guide)
            }
        }
    }
}

/// Where the outline comes from, and that the rest is ours.
struct PreparedSourceNote: View {
    var body: some View {
        PageNote(PreparedEvent.isOutOfDate()
                 ? "Section names and limits are from the DECA Guide for \(PreparedEvent.season), so check them against this season's guide. The advice and questions are original and not official DECA material."
                 : "Section names and limits follow the DECA Guide for \(PreparedEvent.season). The advice and questions are original and not official DECA material. DECA Ontario sets its own deadlines, so check deca.ca and ask your advisor before you submit.")
    }
}

// MARK: - One event

struct PreparedEventView: View {
    let guide: PreparedEvent

    @EnvironmentObject private var store: AppStore
    @Environment(\.glassReduceMotion) private var reduceMotion
    /// The section that is open. The first unfinished one, to begin with.
    @State private var openID: String?
    @State private var practising = false

    private var done: Set<String> { store.settings.preparedDoneIDs }
    private var doneCount: Int { guide.checks.filter { done.contains($0.id) }.count }

    private var event: DECAEvent? {
        store.settings.event.flatMap { guide.codes.contains($0.code) ? $0 : nil }
    }

    /// The student's own event's, or the one the whole group shares.
    private var topic: String? {
        if let event { return PreparedEvent.topic(forCode: event.code) }
        let all = Set(guide.codes.compactMap { PreparedEvent.topic(forCode: $0) })
        return all.count == 1 ? all.first : nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.tileGap) {
                hero
                VStack(alignment: .leading, spacing: Metrics.tileGap) {
                    facts
                    if let topic {
                        PageSection(title: "The \(PreparedEvent.season) brief") {
                            Text(topic)
                                .font(.appCallout)
                                .foregroundStyle(Palette.textPrimary)
                                .lineSpacing(3)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.bottom, 14)
                        }
                    }
                    outline
                    if guide.entry == .none {
                        PageNote("DECA's guide asks for no written entry here. DECA Ontario also collects a pitch deck for these events, so check deca.ca.")
                    }
                    PreparedSourceNote()
                }
                .padding(.horizontal, Metrics.tileGap)
            }
            .padding(.bottom, 12)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FootBar {
                PrimaryButton(title: "Practise presenting", systemImage: "person.wave.2") { practising = true }
            }
        }
        .appCanvas()
        .pinnedBar()
        .navigationDestination(isPresented: $practising) { PresentationPracticeView(guide: guide) }
        .onAppear {
            if openID == nil {
                openID = guide.sections.first { !$0.isOptional && !isDone($0) }?.id
            }
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 12) {
            HeroLabel(event?.name ?? guide.name)
            TwoTone.hero("\(doneCount)", "of \(guide.checks.count) done", size: 72, rolls: true)
                .accessibilityLabel("\(doneCount) of \(guide.checks.count) boxes ticked")
            SegmentBar(total: guide.checks.count, done: doneCount)
        }
        .padding(.top, pinnedBarHeight)
        .padding(.horizontal, 24)
        .blueHero(bottom: 26)
    }

    private var facts: some View {
        PageSection {
            VStack(alignment: .leading, spacing: 16) {
                AdaptiveStack(horizontalSpacing: 6, verticalSpacing: 6) {
                    chip(guide.entry.limit ?? guide.entry.name)
                    chip("\(PreparedEvent.minutes) minutes")
                    chip(guide.team)
                    AXGate { if !$0 { Spacer(minLength: 0) } }
                }
                line(guide.entry.name, entryNote)
                line("You are", guide.role)
                line("The judge is", guide.judge)
            }
            .padding(.vertical, 14)
        }
    }

    private var entryNote: String {
        switch guide.entry {
        case .pages(let n):
            return "Up to \(n) numbered pages, appendix included. The title page and table of contents do not count."
        case .slides(let n):
            return "Up to \(n) slides, with the cover and the appendix included."
        case .none:
            return "Up to \(PreparedEvent.minutes) minutes with the judge, their questions included."
        }
    }

    private func chip(_ text: String) -> some View {
        BlueChip(text: text, ink: Palette.textPrimary, fill: Palette.cardSunken)
    }

    private func line(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.appFootnote.weight(.medium))
                .foregroundStyle(Palette.textSecondary)
            Text(text)
                .font(.appCallout)
                .foregroundStyle(Palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Outline

    private var outline: some View {
        PageSection(title: guide.entry == .none ? "Your presentation" : "Outline",
                    note: "In this order") {
            ForEach(Array(guide.sections.enumerated()), id: \.element.id) { index, section in
                if index > 0 { RowLine() }
                heading(section, number: index + 1)
                if openID == section.id { details(section) }
            }
        }
    }

    private func isDone(_ section: PreparedEvent.Section) -> Bool {
        section.checks.allSatisfy { done.contains($0.id) }
    }

    private func heading(_ section: PreparedEvent.Section, number: Int) -> some View {
        let isOpen = openID == section.id
        let ticked = section.checks.filter { done.contains($0.id) }.count
        return Button {
            Haptics.select()
            withAnimation(reduceMotion ? nil : Motion.snappy) { openID = isOpen ? nil : section.id }
        } label: {
            HStack(spacing: 14) {
                Group {
                    if isDone(section) {
                        Image(systemName: "checkmark").font(.system(size: 13, weight: .bold))
                    } else {
                        Text("\(number)").font(.appSans(14, weight: .semibold))
                    }
                }
                .foregroundStyle(isDone(section) ? Palette.card : Palette.textPrimary)
                .frame(width: 32, height: 32)
                .background(Circle().fill(isDone(section) ? Palette.meterLit : Palette.cardSunken))
                .decorative()
                VStack(alignment: .leading, spacing: 3) {
                    Text(section.title)
                        .font(.appBodyMedium)
                        .foregroundStyle(Palette.textPrimary)
                    Text(section.isOptional ? "Optional" : "\(ticked) of \(section.checks.count)")
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.down")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Palette.textTertiary)
                    .rotationEffect(.degrees(isOpen ? 180 : 0))
                    .decorative()
            }
            .padding(.vertical, 12)
            .frame(minHeight: 60)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Section \(number), \(section.title)")
        .accessibilityValue("\(section.isOptional ? "Optional, " : "")\(ticked) of \(section.checks.count) ticked, \(isOpen ? "open" : "closed")")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { openID = isOpen ? nil : section.id }
    }

    private func details(_ section: PreparedEvent.Section) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(section.about)
                .font(.appCallout)
                .foregroundStyle(Palette.textSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 6)
            ForEach(section.checks) { check in
                let on = done.contains(check.id)
                Button {
                    Haptics.select()
                    withAnimation(reduceMotion ? nil : Motion.quick) {
                        if on {
                            store.settings.preparedDoneIDs.remove(check.id)
                        } else {
                            store.settings.preparedDoneIDs.insert(check.id)
                        }
                    }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: on ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 22, weight: .regular))
                            .foregroundStyle(on ? Palette.meterLit : Palette.textTertiary)
                            .decorative()
                        Text(check.text)
                            .font(.appCallout)
                            .foregroundStyle(on ? Palette.textSecondary : Palette.textPrimary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.vertical, 9)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.leading, 46)
        .padding(.bottom, 12)
        .transition(.opacity)
    }
}
