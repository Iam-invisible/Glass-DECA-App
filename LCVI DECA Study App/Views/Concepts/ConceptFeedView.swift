//
//  ConceptFeedView.swift
//  LCVI DECA Study App
//
//  Concepts one screen at a time, moved through by swiping up, like a reel.
//  A set is 20 concept cards with a quick check after every fifth, then an
//  end card (Models/ConceptFeed.swift).
//
//  The pager is built on a `DragGesture`, not a paging `ScrollView`:
//  `scrollTargetBehavior(.paging)` is iOS 17 against the 16.4 floor, and the
//  rotated-`TabView` workaround has accessibility quirks. Only the current card
//  and its two neighbours are mounted, so a set never lays out 19 screens.
//
//  A concept card carries a row of actions along its bottom
//  (ConceptFeedActions.swift): the cluster as the avatar, then like, notes,
//  save, show again and the full page. Double-tapping the card likes it.
//
//  A concept card is short on purpose: the term and its gist in one everyday
//  line (Scripts/concepts/gists.py) at the top, then the page's diagram drawn
//  for a glance.
//  The explanation and the example stay on the full page, a tap away on the
//  actions. A card that has to be read is a page, and a feed of pages is not
//  something you scroll.
//
//  A card never scrolls inside itself, because an inner scroll view would
//  take the same vertical drag the pager needs. Where the picture does not
//  fit, at the largest text sizes, the card offers the full page instead.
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
    /// Changes with every set, so a new set's cards are new views. Keyed by
    /// position alone, card 1 of the next set kept the last set's state and
    /// its diagram appeared already built.
    @State private var setID = UUID()
    /// Held while a playground's slider is being dragged, so the same touch
    /// does not page the feed.
    @State private var dragLocked = false

    private var current: ConceptFeedItem? { items.indices.contains(index) ? items[index] : nil }

    var body: some View {
        // The cards take the whole screen and the top bar floats over them in
        // glass, so a card slides up underneath it as a reel does. Every card
        // keeps `topBarHeight` clear at its top, so nothing rests under it.
        ZStack(alignment: .top) {
            GeometryReader { geo in
                pager(size: geo.size)
            }
            .clipped()
            topBar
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

    /// The top bar's height, which every card leaves clear.
    private static let topBarHeight: CGFloat = 60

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
                    .floatingGlass(in: Circle())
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
            .padding(.horizontal, 14)
            .frame(height: 30)
            .floatingGlass(in: Capsule(), interactive: false)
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
                card(items[i], size: size, isCurrent: i == index)
                    .id("\(setID)-\(i)")
                    .padding(.top, Self.topBarHeight)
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
        .environment(\.feedDragLock, $dragLocked)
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
                // A playground's slider owns its drag, and a sideways drag is
                // never a page turn.
                if dragLocked || abs(value.translation.width) > abs(value.translation.height) {
                    if drag != 0 { withAnimation(Motion.snappy) { drag = 0 } }
                    return
                }
                let dy = value.translation.height
                // Resist past either end, so the edge is felt rather than hit.
                let atStart = index == 0 && dy > 0
                let atEnd = index == items.count - 1 && dy < 0
                drag = (atStart || atEnd) ? dy * 0.25 : dy
            }
            .onEnded { value in
                if dragLocked || abs(value.translation.width) > abs(value.translation.height) {
                    withAnimation(reduceMotion ? nil : Motion.snappy) { drag = 0 }
                    return
                }
                let dy = value.translation.height
                let flung = value.predictedEndTranslation.height
                // A short card is meant to be flicked past, so a small swipe
                // or a quick flick pages, as a reel does.
                let threshold = height * 0.12
                if dy < -threshold || flung < -height * 0.3 {
                    move(by: 1)
                } else if dy > threshold || flung > height * 0.3 {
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
    private func card(_ item: ConceptFeedItem, size: CGSize, isCurrent: Bool) -> some View {
        switch item.kind {
        case .concept(let concept):
            conceptCard(concept, isFirst: item.id == 0, width: size.width,
                        play: reduceMotion ? .still : (isCurrent ? .playing : .waiting))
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

    /// The idea and its picture over the row of actions. The actions used to
    /// float down the right edge in a rail, which cost the picture 50pt of
    /// width and looked awkward beside it; along the bottom they take height
    /// instead, and the picture gets the card's whole width.
    private func conceptCard(_ concept: Concept, isFirst: Bool, width: CGFloat,
                             play: DiagramPlay) -> some View {
        VStack(spacing: 10) {
            conceptColumn(concept, isFirst: isFirst, width: width, play: play)
            actions(concept)
                .padding(.bottom, 12)
        }
        .padding(.horizontal, Metrics.gutter)
    }

    private func conceptColumn(_ concept: Concept, isFirst: Bool, width: CGFloat,
                               play: DiagramPlay) -> some View {
        // A card is the idea and its picture: the term and its one-line gist
        // first, because that is what a student should read before anything
        // else, then the diagram directly under it. The full page, one tap
        // away in the actions, keeps every word, so nothing here has to be read
        // to move on.
        VStack(spacing: 0) {
            // The space a short diagram leaves is shared out, two parts above
            // to three below. Pinned to the top, a short card sat in the top
            // corner with the lower half empty; dead centre read as low,
            // because the top bar already weights the top of the screen.
            Spacer(minLength: 0)
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 18) {
                caption(concept)
                    // The caption has to leave room for the picture on a card
                    // that cannot scroll, so it stops growing at AX3. The full
                    // page does not.
                    .dynamicTypeSize(...DynamicTypeSize.accessibility3)
                picture(concept, cardWidth: width, play: play)
                if isFirst && !hasSwiped {
                    swipeHint
                }
            }
            // Laid out first, so the picture is offered all the room there is
            // before the spacers take what is left.
            .layoutPriority(1)
            Spacer(minLength: 0)
            Spacer(minLength: 0)
            Spacer(minLength: 0)
        }
        .padding(.top, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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

    /// The picture: the diagram drawn for a glance on a panel that hugs it,
    /// directly under the caption, the two centred in the card together. It tries the largest drawing that fits the
    /// space left and steps down; where none does, at the largest text sizes,
    /// it offers the full page, which has the picture with its notes.
    ///
    /// The panel used to fill all the space the caption left, with the
    /// diagram centred in it and the cluster's glyph bled off a corner. On a
    /// short diagram that was 300pt of empty panel above a small picture and
    /// a faint glyph cutting across it, so the picture read as lost rather
    /// than framed.
    @ViewBuilder
    private func picture(_ concept: Concept, cardWidth: CGFloat, play: DiagramPlay) -> some View {
        if ConceptPlaygrounds.has(concept.id) {
            // A concept that is easier to understand by changing a number
            // and seeing what follows gets a playground here instead of its
            // diagram. The full page keeps the diagram.
            ConceptPlaygrounds.view(for: concept.id)
                .padding(.horizontal, 14)
                .padding(.vertical, 14)
                .background(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                    .fill(Palette.card)
                    .shadow(color: Palette.shadow.opacity(0.06), radius: 18, x: 0, y: 8))
        } else if let diagram = concept.diagram {
            ViewThatFits(in: .vertical) {
                // Largest first, stepping down; each at its own height, so a
                // split's columns and a matrix's cells hug their words instead
                // of stretching down the panel.
                ForEach(Self.glanceSizes(diagram, cardWidth: cardWidth), id: \.self) { glance in
                    panel(diagram, glance: glance, play: play)
                }
                SecondaryButton(title: "See the picture", systemImage: "photo") {
                    openPage = concept
                }
            }
            // Its own height rather than the rest of the card, so the column
            // above can centre it. It is still offered all the room the
            // caption leaves, which is what `ViewThatFits` measures against.
            .frame(maxWidth: .infinity)
        }
    }

    private func panel(_ diagram: ConceptDiagram, glance: CGFloat, play: DiagramPlay) -> some View {
        ConceptDiagramView(diagram: diagram, glance: glance, play: play)
            .fixedSize(horizontal: false, vertical: true)
            // Narrow, because an equation needs every point of width.
            .padding(.horizontal, 10)
            .padding(.vertical, 16)
            .background(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                .fill(Palette.card)
                .shadow(color: Palette.shadow.opacity(0.06), radius: 18, x: 0, y: 8))
    }

    /// The sizes to try, largest first, in steps of 0.15 down to the glance's
    /// own floor.
    private static func glanceSizes(_ diagram: ConceptDiagram, cardWidth: CGFloat) -> [CGFloat] {
        // Capped at 0.9, a touch under the glance's own sizes, which is close
        // to the page's: at 1.3 to 1.6 the picture was reported as too big
        // and in your face. A size that fits stops there rather than growing
        // to fill the card.
        let largest = min(Self.glanceCap, largestGlance(diagram, cardWidth: cardWidth))
        let floor = min(0.8, largest)
        var sizes: [CGFloat] = []
        var size = largest
        while size > floor + 0.01 {
            sizes.append(size)
            size -= 0.15
        }
        sizes.append(floor)
        return sizes
    }

    private static let glanceCap: CGFloat = 0.9

    /// How large a picture may be drawn, now that it has the card's whole
    /// width. A pyramid's levels and a list of steps have room to grow. For
    /// the rest the longest word sets the limit, measured against the width
    /// it actually has on this phone: a word wider than its box breaks in the
    /// middle, which no size is worth. The first pass picked a size per kind
    /// and broke "Demographic", "Psychographic" and "Conversion" that way.
    private static func largestGlance(_ diagram: ConceptDiagram, cardWidth: CGFloat) -> CGFloat {
        // The panel's inside: the card less both gutters and the panel's own
        // padding.
        let panel = cardWidth - Metrics.gutter * 2 - 20
        switch diagram.kind {
        case .pyramid:
            return 1.6
        case .timeline:
            return 1.4
        case .chart:
            return 1.3
        case .stages:
            let stages = diagram.stages ?? []
            guard diagram.shape == .curve, !stages.isEmpty else { return 1.45 }
            // The curve's stage names share the width, 14pt each, 4pt apart.
            let count = CGFloat(stages.count)
            let slot = (panel - 28 - 4 * (count - 1)) / count
            return min(1.4, wordFit(stages.map(\.title), size: 14, in: slot))
        case .equation:
            // Blocks share the width with the operators between them.
            let parts = CGFloat(max(diagram.parts?.count ?? 1, 1))
            let gaps = (parts - 1) * 14 + (2 * parts - 2) * 4
            let block = (panel - gaps) / parts - 10
            let labels = (diagram.parts ?? []).map(\.label)
            return min(1.4, wordFit(labels, size: 12, in: block))
        case .matrix:
            // Two cells and a 6pt gap, each with 12pt of padding a side.
            let cell = (panel - 6) / 2 - 24
            let titles = (diagram.cells ?? []).map(\.title)
            return min(1.4, wordFit(titles, size: 17, in: cell))
        case .split:
            // Two columns and an 8pt gap, 12pt of padding and a bullet.
            let column = (panel - 8) / 2 - 24
            let titles = [diagram.left?.title, diagram.right?.title].compactMap { $0 }
            let items = (diagram.left?.items ?? []) + (diagram.right?.items ?? [])
            return min(1.3, wordFit(titles, size: 17, in: column),
                       wordFit(items, size: 16, weight: AppType.regular, in: column - 11))
        }
    }

    /// The largest scale at which the widest word in `texts`, set at `size`
    /// times that scale, still fits `width`. Never below 0.8, where the page's
    /// own sizes are.
    private static func wordFit(_ texts: [String], size: CGFloat,
                                weight: String = AppType.semibold, in width: CGFloat) -> CGFloat {
        guard let font = UIFont(name: weight, size: size) else { return 1 }
        let widest = texts
            .flatMap { $0.split(separator: " ") }
            .map { (String($0) as NSString).size(withAttributes: [.font: font]).width }
            .max() ?? 0
        guard widest > 0 else { return 1.3 }
        return max(0.8, width / widest)
    }

    private func caption(_ concept: Concept) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            TagPill(text: concept.area.shortTitle, color: Palette.accent,
                    soft: Palette.accentSoft, icon: concept.area.symbol)
                .padding(.bottom, 2)
            Text(concept.term)
                .font(.appTitle)
                .foregroundStyle(Palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(concept.feedLine)
                .font(Self.lineFont)
                .foregroundStyle(Palette.textPrimary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The gist under the picture. Sans rather than the serif, because it is
    /// the one sentence on the card and it has to read at a glance.
    private static let lineFont = Font.custom(AppType.regular, size: 17, relativeTo: .body)

    private var swipeHint: some View {
        HStack(spacing: 6) {
            Image(systemName: "chevron.up")
                .font(.system(size: 12, weight: .bold))
            Text("Swipe up for the next card")
                .font(.appCaptionBold)
        }
        .foregroundStyle(Palette.textSecondary)
        .frame(maxWidth: .infinity, alignment: .leading)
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

    // MARK: - Actions

    private func actions(_ concept: Concept) -> some View {
        let settings = store.settings
        return ConceptFeedActions(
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
        setID = UUID()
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
