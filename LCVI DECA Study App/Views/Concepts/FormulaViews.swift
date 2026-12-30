//
//  FormulaViews.swift
//  LCVI DECA Study App
//
//  Every formula on one page, and a ten-question drill on them. Practice only:
//  the real cluster exam has no formula sheet, so neither does ours.
//

import SwiftUI

// MARK: - Sheet

struct FormulaListView: View {
    @EnvironmentObject private var store: AppStore
    @State private var ownOnly = true
    @State private var drill: Drill?

    private struct Drill: Identifiable {
        let id = UUID()
        let areas: Set<ConceptArea>
    }

    private var ownArea: ConceptArea? {
        store.settings.selectionCluster.flatMap { ConceptArea(rawValue: $0.rawValue) }
    }

    private var areas: [ConceptArea] {
        guard let ownArea else { return [.shared] + ConceptArea.allCases.filter { $0 != .shared } }
        let first = [ownArea, .shared]
        return ownOnly ? first : first + ConceptArea.allCases.filter { !first.contains($0) }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Metrics.tileGap) {
                if let ownArea {
                    AdaptiveStack(horizontalSpacing: 6, verticalSpacing: 6) {
                        PickChip(title: ownArea.shortTitle, selected: ownOnly) { ownOnly = true }
                        PickChip(title: "All clusters", selected: !ownOnly) { ownOnly = false }
                    }
                    .padding(.vertical, 6)
                }

                ForEach(areas) { area in
                    let formulas = ConceptLibrary.all
                        .filter { $0.area == area && $0.formula != nil }
                        .sorted { $0.term.localizedCaseInsensitiveCompare($1.term) == .orderedAscending }
                    PageSection(title: area.title, note: "\(formulas.count)") {
                        ForEach(Array(formulas.enumerated()), id: \.element.id) { index, concept in
                            if index > 0 { RowLine() }
                            NavigationLink(value: concept) { row(concept) }
                                .buttonStyle(PressableButtonStyle(scale: 0.99, haptic: false))
                        }
                    }
                }
                PageNote("Original study notes written for Glass. Not official DECA material. There is no formula sheet in a cluster exam.")
            }
            .padding(Metrics.tileGap)
            .padding(.bottom, 20)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FootBar {
                PrimaryButton(title: "Practise formulas") { drill = Drill(areas: Set(areas)) }
            }
        }
        .appCanvas()
        .bluePage("Formulas")
        .navigationDestination(for: Concept.self) { ConceptPageView(concept: $0) }
        .fullScreenCover(item: $drill) { drill in
            FormulaDrillView(areas: drill.areas).environmentObject(store)
        }
    }

    private func row(_ concept: Concept) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(concept.term)
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                Text(concept.formula ?? "")
                    .font(.appBodyMedium)
                    .foregroundStyle(Palette.textPrimary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Palette.textTertiary)
                .decorative()
        }
        .padding(.vertical, 13)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(concept.term). \(SpokenText.formula(concept.formula ?? ""))")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Drill

/// Ten formulas, one tap each. It pays no coins and records no answers, since
/// these are not questions from the bank. It only remembers which were missed,
/// so they come first next time.
struct FormulaDrillView: View {
    let areas: Set<ConceptArea>

    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.glassReduceMotion) private var reduceMotion

    @State private var rounds: [FormulaRound] = []
    @State private var index = 0
    @State private var picked: Int?
    @State private var results: [Bool] = []
    @State private var openConcept: Concept?
    @AccessibilityFocusState private var resultFocused: Bool
    @StateObject private var dealer = CardDealer()

    private var finished: Bool { !rounds.isEmpty && index >= rounds.count }

    var body: some View {
        ZStack {
            Palette.canvas.ignoresSafeArea()
            if finished {
                summary.transition(.opacity)
            } else if rounds.indices.contains(index) {
                question(rounds[index]).transition(.opacity)
            }
        }
        .statusInk(overBlue: true)
        .celebrationLayer(isFullScreen: true)
        .bunnyLayer(isFullScreen: true)
        .interactiveDismissDisabled(true)
        .onAppear { if rounds.isEmpty { start() } }
        .sheet(item: $openConcept) { ConceptSheet(concept: $0).environmentObject(store) }
    }

    private func start() {
        rounds = FormulaRound.set(from: areas, missed: store.settings.missedFormulaIDs)
        index = 0
        picked = nil
        results = []
        SoundEffects.prepare()
    }

    // MARK: Asking

    private func question(_ round: FormulaRound) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                RoundButton(symbol: "xmark", label: "Close", ink: .white, fill: .white.opacity(0.16)) { dismiss() }
                SegmentBar(total: rounds.count, done: results.count, lit: .white, unlit: .white.opacity(0.26), height: 8)
                    .accessibilityElement()
                    .accessibilityLabel("Formula \(index + 1) of \(rounds.count)")
            }
            .padding(.horizontal, 18)
            .padding(.top, 6)
            .padding(.bottom, 10)
            .questionBar()
            .zIndex(1)

            ScrollView {
                VStack(spacing: 8) {
                    StemCard {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(round.question)
                                .font(.appFootnote)
                                .foregroundStyle(Palette.textSecondary)
                            Text(round.prompt)
                                .font(.appStem)
                                .foregroundStyle(Palette.textPrimary)
                                .lineSpacing(4)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityLabel(SpokenText.formula(round.prompt))
                        }
                    }
                    .dealt(by: dealer)
                    ForEach(Array(round.choices.enumerated()), id: \.element.id) { slot, choice in
                        AnswerChoiceButton(letter: AnswerLetter(rawValue: slot)?.label ?? "?",
                                           text: round.text(choice),
                                           state: state(slot, round),
                                           isLocked: picked != nil) { answer(slot, round) }
                            .dealtRow(slot, by: dealer)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 14)
                .questionBlue()
                .id(index)
            }

            if let picked {
                let right = picked == round.correctIndex
                FootPanel {
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(right ? "Correct" : "Not quite")
                                .font(.appTitle)
                                .tracking(-0.5)
                                .foregroundStyle(right ? Palette.successInk : Palette.dangerInk)
                            Text(round.formula.concept.formula ?? "")
                                .font(.appCallout)
                                .foregroundStyle(Palette.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(right ? "Correct" : "Not quite"). \(SpokenText.formula(round.formula.concept.formula ?? ""))")
                        .accessibilityFocused($resultFocused)
                        AdaptiveStack(horizontalSpacing: 8, verticalSpacing: 8) {
                            AXGate { isAX in
                                SecondaryButton(title: "Explain") { openConcept = round.formula.concept }
                                    .frame(width: isAX ? nil : 116)
                            }
                            PrimaryButton(title: index == rounds.count - 1 ? "Finish" : "Next", minHeight: 54) { next() }
                        }
                    }
                }
                .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
    }

    private func state(_ slot: Int, _ round: FormulaRound) -> AnswerChoiceState {
        guard let picked else { return .neutral }
        if slot == round.correctIndex { return .correct }
        return slot == picked ? .wrong : .dimmed
    }

    private func answer(_ slot: Int, _ round: FormulaRound) {
        guard picked == nil else { return }
        let right = slot == round.correctIndex
        if right {
            Haptics.success()
            SoundEffects.correct()
            store.settings.missedFormulaIDs.remove(round.formula.id)
        } else {
            Haptics.error()
            SoundEffects.wrong()
            store.settings.missedFormulaIDs.insert(round.formula.id)
        }
        results.append(right)
        withAnimation(reduceMotion ? nil : Motion.reveal) { picked = slot }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { resultFocused = true }
    }

    private func next() {
        guard !dealer.isSwapping else { return }
        Haptics.tap()
        guard index < rounds.count - 1, !reduceMotion, !UIAccessibility.isVoiceOverRunning else { return advance() }
        dealer.turn(forward: true, animated: true) { advance() }
    }

    private func advance() {
        withAnimation(reduceMotion ? nil : Motion.snappy) { picked = nil }
        // The new card is dealt in, so only the way to the summary fades.
        if index == rounds.count - 1 {
            withAnimation(reduceMotion ? nil : Motion.snappy) { index += 1 }
        } else {
            index += 1
        }
        if finished { Haptics.sessionComplete() }
    }

    // MARK: Done

    private var missed: [FormulaRound] {
        zip(rounds, results).filter { !$0.1 }.map(\.0)
    }

    private var summary: some View {
        ScrollView {
            VStack(spacing: Metrics.tileGap) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        HeroLabel("Formulas")
                        Spacer()
                        RoundButton(symbol: "xmark", label: "Done", ink: .white, fill: .white.opacity(0.16)) { dismiss() }
                    }
                    TwoTone.hero("\(results.filter { $0 }.count)", "/\(results.count)", size: 84)
                }
                .padding(.horizontal, 24)
                .blueHero(bottom: 26)

                Group {
                    if missed.isEmpty {
                        InfoBanner(systemImage: "checkmark.seal.fill", title: "All of them right",
                                   message: "Try all clusters, or go again for ten more.", tint: Palette.success)
                    } else {
                        PageSection(title: "Look at these again") {
                            ForEach(Array(missed.enumerated()), id: \.element.id) { index, round in
                                if index > 0 { RowLine() }
                                PlainRowButton(row: PlainRow(title: round.formula.concept.term, value: "",
                                                             detail: round.formula.concept.formula) {
                                    openConcept = round.formula.concept
                                })
                            }
                        }
                        PageNote("These come first in your next set.")
                    }
                }
                .padding(.horizontal, Metrics.tileGap)
            }
            .padding(.bottom, 20)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FootBar {
                AdaptiveStack(horizontalSpacing: 8, verticalSpacing: 8) {
                    AXGate { isAX in
                        SecondaryButton(title: "Done") { dismiss() }
                            .frame(width: isAX ? nil : 96)
                    }
                    PrimaryButton(title: "Go again", minHeight: 54) {
                        withAnimation(reduceMotion ? nil : Motion.gentle) { start() }
                    }
                }
            }
        }
    }
}
