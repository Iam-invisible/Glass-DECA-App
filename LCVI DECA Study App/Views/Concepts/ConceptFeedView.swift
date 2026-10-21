//
//  ConceptFeedView.swift
//  LCVI DECA Study App
//
//  Concepts one screen at a time, moved through by swiping up, like a reel.
//  A set is 15 concept cards with a quick check after every fourth, then an
//  end card (Models/ConceptFeed.swift). It is the same content as the concept
//  pages, laid out to fill the screen.
//
//  The pager is built on a `DragGesture`, not a paging `ScrollView`:
//  `scrollTargetBehavior(.paging)` is iOS 17 against the 16.4 floor, and the
//  rotated-`TabView` workaround has accessibility quirks. Only the current card
//  and its two neighbours are mounted, so a set never lays out 19 screens.
//
//  A concept card carries a reel's action rail down its right edge
//  (ConceptFeedRail.swift): the cluster as the avatar, then like, notes, save,
//  show again and the full page. Double-tapping the card likes it.
//
//  A card never scrolls inside itself, because an inner scroll view would
//  take the same vertical drag the pager needs. `ViewThatFits` picks the
//  fullest layout that fits instead, and the smallest always offers the full
//  page.
//

import SwiftUI
import UIKit

struct ConceptFeedView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.glassReduceMotion) private var reduceMotion

    @State private var items: [ConceptFeedItem] = []
    @State private var index = 0
    @State private var drag: CGFloat = 0
    /// The choice picked on each quick check, by item id, in presented order.
    @State private var answers: [Int: Int] = [:]
    @State private var checkShownAt: [Int: Date] = [:]
    @State private var openPage: Concept?
    @State private var notesFor: Concept?
    @State private var bursts: [HeartBurst] = []
    @State private var hasSwiped = false

    private var current: ConceptFeedItem? { items.indices.contains(index) ? items[index] : nil }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            GeometryReader { geo in
                pager(size: geo.size)
            }
            .clipped()
        }
        .background(Palette.canvas.ignoresSafeArea())
        .overlay(GrainOverlay().allowsHitTesting(false))
        .celebrationLayer(isFullScreen: true)
        .bunnyLayer(isFullScreen: true)
        .sheet(item: $openPage) { concept in
            ConceptSheet(concept: concept)
                .environmentObject(store)
        }
        .onAppear {
            if items.isEmpty { startSet() }
        }
        .onChange(of: index) { _ in arrived() }
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack(spacing: 12) {
            Button {
                Haptics.tap()
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Palette.textPrimary)
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(Palette.cardSunken))
                    .hitTarget()
            }
            .buttonStyle(PressableButtonStyle(scale: 0.92, haptic: false))
            .accessibilityLabel("Close")

            // One segment per card, like a story's progress row. The end card
            // has none: reaching it is the row being full.
            HStack(spacing: 3) {
                ForEach(items.filter { if case .end = $0.kind { return false }; return true }) { item in
                    Capsule()
                        .fill(item.id <= index ? Palette.accent : Palette.cardSunken)
                        .frame(height: 4)
                }
            }
            .animation(reduceMotion ? nil : Motion.snappy, value: index)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Card \(min(index + 1, cardCount)) of \(cardCount)")
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.top, 8)
        .padding(.bottom, 10)
    }

    private var cardCount: Int { max(items.count - 1, 0) }

    // MARK: - Pager

    private func pager(size: CGSize) -> some View {
        ZStack {
            ForEach(visibleIndices, id: \.self) { i in
                card(items[i], size: size)
                    .frame(width: size.width, height: size.height)
                    .offset(y: reduceMotion ? 0 : CGFloat(i - index) * size.height + drag)
                    .transition(.opacity)
                    .accessibilityHidden(i != index)
            }
        }
        .frame(width: size.width, height: size.height)
        .contentShape(Rectangle())
        // On the pager rather than beside the other sheet: two sheets on one
        // view is a pairing iOS 16 does not always present.
        .sheet(item: $notesFor) { concept in
            ConceptNotesSheet(concept: concept)
                .environmentObject(store)
        }
        // Simultaneous, so a swipe that starts on an answer or a button still
        // pages. A swipe past the threshold ends far outside a 56pt row, so
        // the button under it does not also fire.
        .simultaneousGesture(dragGesture(height: size.height))
        .accessibilityElement(children: .contain)
        .accessibilityScrollAction { edge in
            switch edge {
            case .bottom: move(by: 1)
            case .top:    move(by: -1)
            default:      break
            }
        }
    }

    /// The card on screen and the two beside it. Under Reduce Motion only the
    /// card on screen, which cross-fades instead of sliding.
    private var visibleIndices: [Int] {
        guard !items.isEmpty else { return [] }
        if reduceMotion { return [index] }
        return [index - 1, index, index + 1].filter { items.indices.contains($0) }
    }

    private func dragGesture(height: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                guard !reduceMotion else { return }
                let dy = value.translation.height
                // Resist past either end, so the edge is felt rather than hit.
                let atStart = index == 0 && dy > 0
                let atEnd = index == items.count - 1 && dy < 0
                drag = (atStart || atEnd) ? dy * 0.25 : dy
            }
            .onEnded { value in
                let dy = value.translation.height
                let flung = value.predictedEndTranslation.height
                let threshold = height * 0.18
                if dy < -threshold || flung < -height * 0.45 {
                    move(by: 1)
                } else if dy > threshold || flung > height * 0.45 {
                    move(by: -1)
                } else {
                    withAnimation(reduceMotion ? nil : Motion.snappy) { drag = 0 }
                }
            }
    }

    private func move(by step: Int) {
        let target = index + step
        guard items.indices.contains(target) else {
            withAnimation(reduceMotion ? nil : Motion.snappy) { drag = 0 }
            return
        }
        Haptics.select()
        if step > 0 { hasSwiped = true }
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : Motion.page) {
            index = target
            drag = 0
        }
    }

    // MARK: - Cards

    @ViewBuilder
    private func card(_ item: ConceptFeedItem, size: CGSize) -> some View {
        switch item.kind {
        case .concept(let concept):
            conceptCard(concept, isFirst: item.id == 0)
                .accessibilityAction(named: "Next card") { move(by: 1) }
                .accessibilityAction(named: "Previous card") { move(by: -1) }
        case .check(let question, let conceptID):
            checkCard(question, conceptID: conceptID, itemID: item.id)
                .accessibilityAction(named: "Next card") { move(by: 1) }
                .accessibilityAction(named: "Previous card") { move(by: -1) }
        case .end:
            endCard
        }
    }

    private func conceptCard(_ concept: Concept, isFirst: Bool) -> some View {
        HStack(alignment: .bottom, spacing: 6) {
            conceptColumn(concept, isFirst: isFirst)
            rail(concept)
                .padding(.bottom, 16)
        }
        .padding(.leading, Metrics.gutter)
        .padding(.trailing, 6)
    }

    private func conceptColumn(_ concept: Concept, isFirst: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // The picture outranks the prose here: a feed card is for seeing
            // the idea, and the full page keeps every word. An average card's
            // text is about 400pt, which left an iPhone 8 85pt for a diagram
            // and a 6.1-inch phone about 200, against a chart's 240, so the
            // first version of this list dropped the diagram on most phones.
            ViewThatFits(in: .vertical) {
                conceptBody(concept, diagram: true, explanation: true, example: true)
                conceptBody(concept, diagram: true, explanation: true, example: false)
                conceptBody(concept, diagram: true, explanation: false, example: false)
                conceptBody(concept, diagram: false, explanation: true, example: true)
                conceptBody(concept, diagram: false, explanation: true, example: false)
                compactConcept(concept)
            }
            if isFirst && !hasSwiped {
                swipeHint.padding(.top, 10)
            }
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .contentShape(Rectangle())
        // A reel's double-tap. It only ever likes, never unlikes, and throws
        // a heart up where the finger was. `SpatialTapGesture` rather than
        // `onTapGesture(count:coordinateSpace:)`, which is iOS 17.
        .gesture(SpatialTapGesture(count: 2).onEnded { value in
            doubleTapped(concept, at: value.location)
        })
        .overlay {
            ZStack {
                ForEach(bursts.filter { $0.conceptID == concept.id }) { HeartBurstView(burst: $0) }
            }
            .allowsHitTesting(false)
        }
    }

    private func conceptBody(_ concept: Concept, diagram showsDiagram: Bool,
                             explanation showsExplanation: Bool,
                             example showsExample: Bool) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            TagPill(text: concept.area.shortTitle, color: Palette.accent,
                    soft: Palette.accentSoft, icon: concept.area.symbol)
            Text(concept.term)
                .font(.appLargeTitle)
                .foregroundStyle(Palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(concept.definition)
                .font(.appSectionTitle)
                .foregroundStyle(Palette.textPrimary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            if showsExplanation {
                Text(concept.explanation)
                    .font(.appBody)
                    .foregroundStyle(Palette.textSecondary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if showsDiagram, let diagram = concept.diagram {
                ConceptDiagramView(diagram: diagram)
            }
            if !showsExplanation {
                Button {
                    Haptics.tap()
                    openPage = concept
                } label: {
                    Label("Read the explanation", systemImage: "text.alignleft")
                        .font(.appSans(15, weight: .semibold))
                        .foregroundStyle(Palette.accent)
                        .hitTarget()
                }
                .buttonStyle(PressableButtonStyle(scale: 0.96, haptic: false))
            }
            if showsExample {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Example", systemImage: "text.alignleft")
                        .font(.appCaptionBold)
                        .foregroundStyle(Palette.textSecondary)
                    Text(concept.example)
                        .font(.appCallout)
                        .foregroundStyle(Palette.textPrimary)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .appCard(padding: 14)
            }
        }
    }

    /// The fallback when nothing else fits, at the largest text sizes: the
    /// idea in two lines and the way to the whole page.
    private func compactConcept(_ concept: Concept) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(concept.term)
                .font(.appTitle)
                .foregroundStyle(Palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(concept.definition)
                .font(.appBody)
                .foregroundStyle(Palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            SecondaryButton(title: "Read the full page", systemImage: "book") {
                openPage = concept
            }
        }
    }

    private var swipeHint: some View {
        HStack(spacing: 6) {
            Image(systemName: "chevron.up")
                .font(.system(size: 12, weight: .bold))
            Text("Swipe up for the next card")
                .font(.appCaptionBold)
        }
        .foregroundStyle(Palette.textSecondary)
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }

    // MARK: Quick check

    private func checkCard(_ question: QuestionData, conceptID: String, itemID: Int) -> some View {
        let picked = answers[itemID]
        let term = ConceptLibrary.concept(conceptID)?.term
        return ViewThatFits(in: .vertical) {
            checkBody(question, term: term, picked: picked, itemID: itemID, showsExplanation: true)
            checkBody(question, term: term, picked: picked, itemID: itemID, showsExplanation: false)
            ScrollView {
                checkBody(question, term: term, picked: picked, itemID: itemID, showsExplanation: true)
            }
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }

    private func checkBody(_ question: QuestionData, term: String?, picked: Int?,
                           itemID: Int, showsExplanation: Bool) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Label("Quick check", systemImage: "checkmark.circle")
                    .font(.appCaptionBold)
                    .foregroundStyle(Palette.accent)
                if let term {
                    Text("A practice question on \(term.lowercased())")
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                }
            }
            Text(question.text)
                .font(.appQuestion)
                .foregroundStyle(Palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 9) {
                ForEach(Array(question.choices.enumerated()), id: \.offset) { choice, text in
                    AnswerChoiceButton(letter: AnswerLetter(rawValue: choice)?.label ?? "?",
                                       text: text,
                                       state: state(choice, picked: picked, correct: question.correctIndex),
                                       isLocked: picked != nil) {
                        answer(question, choice: choice, itemID: itemID)
                    }
                }
            }
            if let picked {
                let isCorrect = picked == question.correctIndex
                VStack(alignment: .leading, spacing: 6) {
                    Text(isCorrect ? "Correct"
                         : "Answer \(AnswerLetter(rawValue: question.correctIndex)?.label ?? "") is correct")
                        .font(.appHeadline)
                        .foregroundStyle(isCorrect ? Palette.success : Palette.textPrimary)
                    if showsExplanation, !question.explanation.isEmpty {
                        Text(question.explanation)
                            .font(.appCallout)
                            .foregroundStyle(Palette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .transition(.opacity)
            }
        }
    }

    private func state(_ choice: Int, picked: Int?, correct: Int) -> AnswerChoiceState {
        guard let picked else { return .neutral }
        if choice == correct { return .correct }
        if choice == picked { return .wrong }
        return .dimmed
    }

    /// One tap answers, because a reel has no Submit button. It is recorded
    /// like any practice answer, so it counts toward the day and the
    /// spaced-repetition schedule, and a miss goes to the Mistake Notebook.
    private func answer(_ question: QuestionData, choice: Int, itemID: Int) {
        guard answers[itemID] == nil else { return }
        let isCorrect = choice == question.correctIndex
        withAnimation(reduceMotion ? nil : Motion.reveal) { answers[itemID] = choice }
        if isCorrect {
            Haptics.success()
            SoundEffects.correct()
        } else {
            Haptics.error()
            SoundEffects.wrong()
        }
        let seconds = Date().timeIntervalSince(checkShownAt[itemID] ?? Date())
        store.recordAnswer(question: question, selectedIndex: choice, seconds: seconds,
                           sessionID: nil, mode: .topic)
        if UIAccessibility.isVoiceOverRunning {
            UIAccessibility.post(notification: .announcement,
                                 argument: isCorrect ? "Correct" : "Not quite. Swipe up to continue.")
        }
    }

    // MARK: End

    private var endCard: some View {
        let concepts = items.filter { $0.concept != nil }.count
        let checks = items.compactMap { item -> (Int, Int)? in
            guard case .check(let question, _) = item.kind, let picked = answers[item.id] else { return nil }
            return (picked, question.correctIndex)
        }
        let right = checks.filter { $0.0 == $0.1 }.count
        return VStack(spacing: 18) {
            Image(systemName: "checkmark.seal")
                .font(.system(size: 44, weight: .regular))
                .foregroundStyle(Palette.accent)
                .decorative()
            Text("Set done")
                .font(.appLargeTitle)
                .foregroundStyle(Palette.textPrimary)
            VStack(spacing: 6) {
                Text("You read \(concepts) concept\(concepts == 1 ? "" : "s").")
                if !checks.isEmpty {
                    Text("Quick checks: \(right) of \(checks.count) right.")
                }
            }
            .font(.appBody)
            .foregroundStyle(Palette.textSecondary)
            .multilineTextAlignment(.center)

            VStack(spacing: 10) {
                PrimaryButton(title: "Start another set", systemImage: "arrow.clockwise") {
                    startSet()
                }
                SecondaryButton(title: "Done") { dismiss() }
            }
            .padding(.top, 8)
        }
        .padding(.horizontal, Metrics.gutter)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Rail

    private func rail(_ concept: Concept) -> some View {
        let settings = store.settings
        return ConceptFeedRail(
            concept: concept,
            isLiked: settings.likedConceptIDs.contains(concept.id),
            isSaved: settings.savedConceptIDs.contains(concept.id),
            isAgain: settings.againConceptIDs.contains(concept.id),
            noteCount: settings.conceptNotes[concept.id]?.count ?? 0,
            onLike: { toggle(concept.id, in: \.likedConceptIDs) },
            onNotes: { notesFor = concept },
            onSave: { toggle(concept.id, in: \.savedConceptIDs) },
            onAgain: { toggle(concept.id, in: \.againConceptIDs) },
            onPage: { openPage = concept })
    }

    private func doubleTapped(_ concept: Concept, at location: CGPoint) {
        if !store.settings.likedConceptIDs.contains(concept.id) {
            store.settings.likedConceptIDs.insert(concept.id)
        }
        Haptics.impact(.medium, intensity: 0.8)
        guard !reduceMotion else { return }
        let burst = HeartBurst(conceptID: concept.id, location: location, tilt: .random(in: -14...14))
        bursts.append(burst)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            bursts.removeAll { $0.id == burst.id }
        }
    }

    private func toggle(_ id: String, in key: ReferenceWritableKeyPath<UserSettings, Set<String>>) {
        if store.settings[keyPath: key].contains(id) {
            store.settings[keyPath: key].remove(id)
        } else {
            store.settings[keyPath: key].insert(id)
        }
    }

    // MARK: - Set

    private func startSet() {
        let built = ConceptFeedBuilder.build(store: store)
        answers = [:]
        checkShownAt = [:]
        // A concept asked to be shown again is shown now, so the mark is
        // spent. Tapping Show again on its card puts it back.
        let shown = Set(built.compactMap { $0.concept?.id })
        store.settings.againConceptIDs.subtract(shown)
        withAnimation(reduceMotion ? nil : Motion.gentle) {
            items = built
            index = 0
            drag = 0
        }
        arrived()
    }

    private func arrived() {
        guard let item = current else { return }
        switch item.kind {
        case .concept(let concept):
            store.settings.conceptSeenAt[concept.id] = Date().timeIntervalSince1970
        case .check:
            if checkShownAt[item.id] == nil { checkShownAt[item.id] = Date() }
        case .end:
            Haptics.success()
        }
    }
}
