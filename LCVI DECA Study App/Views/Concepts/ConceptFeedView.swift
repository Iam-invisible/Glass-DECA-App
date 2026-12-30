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
//  A concept is drawn the way Today is: the idea large on the blue, then one
//  white card with the edges of the cards still to come behind it. The card
//  carries the picture and three actions (ConceptFeedActions.swift): like,
//  save and read. Notes and Show again are on the page Read opens.
//  Double-tapping likes it.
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
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var items: [ConceptFeedItem] = []
    @State private var index = 0
    @State private var drag: CGFloat = 0
    /// The choice picked on each quick check, by item id, in presented order.
    @State private var answers: [Int: Int] = [:]
    @State private var checkShownAt: [Int: Date] = [:]
    @State private var openPage: Concept?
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
        VStack(spacing: 0) {
            topBar
            GeometryReader { geo in
                pager(size: geo.size)
            }
            .clipped()
        }
        .background(HeroBackground(fullPage: true).ignoresSafeArea())
        .statusInk(overBlue: true)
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
        HStack(spacing: 14) {
            RoundButton(symbol: "xmark", label: "Close", ink: .white, fill: .white.opacity(0.16)) {
                dismiss()
            }
            // One block per card. The end card has none: reaching it is the
            // row being full.
            SegmentBar(total: cardCount, done: min(index + 1, cardCount), height: 6)
                .animation(reduceMotion ? nil : Motion.snappy, value: index)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Card \(min(index + 1, cardCount)) of \(cardCount)")
        }
        .padding(.leading, 12)
        .padding(.trailing, 24)
        .padding(.vertical, 10)
    }

    private var cardCount: Int { max(items.count - 1, 0) }

    // MARK: - Pager

    private func pager(size: CGSize) -> some View {
        ZStack {
            ForEach(visibleIndices, id: \.self) { i in
                card(items[i], size: size, isCurrent: i == index)
                    .id("\(setID)-\(i)")
                    .frame(width: size.width, height: size.height)
                    .offset(y: reduceMotion ? 0 : CGFloat(i - index) * size.height + drag)
                    .transition(.opacity)
                    .accessibilityHidden(i != index)
            }
        }
        .frame(width: size.width, height: size.height)
        .contentShape(Rectangle())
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
            conceptCard(concept, isFirst: item.id == 0, size: size,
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

    /// The idea on the blue, then one white card of the deck with its picture
    /// and the actions, the way Today sets its figure over its deck.
    private func conceptCard(_ concept: Concept, isFirst: Bool, size: CGSize,
                             play: DiagramPlay) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            caption(concept, isFirst: isFirst, compact: size.height < 640)
                // The caption has to leave room for the picture on a card
                // that cannot scroll, so it stops growing at AX3. The full
                // page does not.
                .dynamicTypeSize(...DynamicTypeSize.accessibility3)
                .padding(.horizontal, 24)
                // Laid out first, so the picture is offered all the room that
                // is left before the spacers share out the rest.
                .layoutPriority(2)
            Spacer(minLength: 14)
            deckCard(concept, size: size, play: play)
                .layoutPriority(1)
                .padding(.horizontal, Metrics.gutter)
                .padding(.bottom, 10)
        }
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

    /// The white card: the picture, centred over the actions. It is at least
    /// half the page so a short diagram still has a card under it, and grows
    /// for a tall one.
    private func deckCard(_ concept: Concept, size: CGSize, play: DiagramPlay) -> some View {
        picture(concept, cardWidth: size.width, play: play)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, Self.cardInset)
            .padding(.top, 22)
            .padding(.bottom, 20)
            .frame(minHeight: typeSize.isAccessibilitySize ? nil
                   : size.height * 0.5 - ConceptFeedActions.height)
            .padding(.bottom, ConceptFeedActions.height)
            .overlay(alignment: .bottom) { actions(concept) }
            .background { DeckCardBackground() }
            .padding(.top, DeckCardBackground.reach)
    }

    private static let cardInset: CGFloat = 18

    /// The diagram drawn for a glance. It tries the largest drawing that fits
    /// the space left and steps down; where none does, at the largest text
    /// sizes, it offers the full page, which has the picture with its notes.
    @ViewBuilder
    private func picture(_ concept: Concept, cardWidth: CGFloat, play: DiagramPlay) -> some View {
        if ConceptPlaygrounds.has(concept.id) {
            // A concept that is easier to understand by changing a number
            // and seeing what follows gets a playground here instead of its
            // diagram. The full page keeps the diagram.
            ConceptPlaygrounds.view(for: concept.id)
        } else if let diagram = concept.diagram {
            ViewThatFits(in: .vertical) {
                // Largest first, stepping down; each at its own height, so a
                // split's columns and a matrix's cells hug their words instead
                // of stretching down the card.
                ForEach(Self.glanceSizes(diagram, cardWidth: cardWidth), id: \.self) { glance in
                    ConceptDiagramView(diagram: diagram, glance: glance, play: play)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ConceptDiagramView(diagram: diagram, glance: Self.glanceSizes(diagram, cardWidth: cardWidth).last ?? 0.8,
                                   play: play, brief: true)
                    .fixedSize(horizontal: false, vertical: true)
                SecondaryButton(title: "See the picture", systemImage: "photo") {
                    openPage = concept
                }
            }
        }
    }

    /// The sizes to try, largest first, down to the glance's own floor.
    private static func glanceSizes(_ diagram: ConceptDiagram, cardWidth: CGFloat) -> [CGFloat] {
        // 1 is the size the shapes were drawn at, close to the page's own. At
        // 1.3 to 1.6 the picture was reported as too big and in your face.
        let largest = min(1, largestGlance(diagram, cardWidth: cardWidth))
        let floor = min(0.8, largest)
        var sizes: [CGFloat] = []
        var size = largest
        while size > floor + 0.01 {
            sizes.append(size)
            size -= 0.1
        }
        sizes.append(floor)
        return sizes
    }

    /// How large a picture may be drawn in the card's width. Rows down the
    /// card have room at any size. Where words share the width, the longest
    /// one sets the limit, measured against the room it has on this phone: a
    /// word wider than its box breaks in the middle, which no size is worth.
    private static func largestGlance(_ diagram: ConceptDiagram, cardWidth: CGFloat) -> CGFloat {
        let inside = cardWidth - Metrics.gutter * 2 - cardInset * 2
        switch diagram.kind {
        case .pyramid, .timeline, .chart, .equation:
            return 1
        case .stages:
            let stages = diagram.stages ?? []
            guard diagram.shape == .curve, !stages.isEmpty else { return 1 }
            // The curve's stage names share the width, 14pt each, 4pt apart.
            let count = CGFloat(stages.count)
            return wordFit(stages.map(\.title), size: 14, in: (inside - 4 * (count - 1)) / count)
        case .matrix:
            // Two cells and a 6pt gap, each with 14pt of padding a side.
            let titles = (diagram.cells ?? []).map(\.title)
            return wordFit(titles, size: 18, in: (inside - 6) / 2 - 28)
        case .split:
            let column = (inside - 6) / 2 - 28
            let titles = [diagram.left?.title, diagram.right?.title].compactMap { $0 }
            let items = (diagram.left?.items ?? []) + (diagram.right?.items ?? [])
            return min(wordFit(titles, size: 18, in: column),
                       wordFit(items, size: 15.5, weight: AppType.regular, in: column))
        }
    }

    /// The largest scale at which the widest word in `texts`, set at `size`
    /// times that scale, still fits `width`. Never below 0.7.
    private static func wordFit(_ texts: [String], size: CGFloat,
                                weight: String = AppType.medium, in width: CGFloat) -> CGFloat {
        guard let font = UIFont(name: weight, size: size) else { return 1 }
        let widest = texts
            .flatMap { $0.split(separator: " ") }
            .map { (String($0) as NSString).size(withAttributes: [.font: font]).width }
            .max() ?? 0
        guard widest > 0 else { return 1 }
        return max(0.7, (width - 1) / widest)
    }

    /// Two clusters' full names take two lines beside the swipe hint, and
    /// their short ones are abbreviations.
    private static func areaName(_ area: ConceptArea) -> String {
        switch area {
        case .businessManagement: return "Business Management"
        case .entrepreneurship:   return "Entrepreneurship"
        default:                  return area.title
        }
    }

    private func caption(_ concept: Concept, isFirst: Bool, compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(Self.areaName(concept.area))
                    .frame(maxWidth: .infinity, alignment: .leading)
                if isFirst && !hasSwiped {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text("Swipe up")
                        Image(systemName: "chevron.up").font(.system(size: 12, weight: .semibold))
                    }
                    .accessibilityHidden(true)
                }
            }
            .font(.appBodyMedium)
            .padding(.bottom, 8)
            Text(concept.term)
                // Smaller on an iPhone 8, where a second line of it would take
                // the height the picture needs.
                .font(compact ? .appLargeTitle : .appFeedTerm)
                .tracking(compact ? -0.9 : -1.4)
                .lineSpacing(-2)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(concept.feedLine)
                .font(.appBody)
                .lineSpacing(3)
                .foregroundStyle(Palette.heroText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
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

    /// The same card and answers as a practice question.
    private func checkBody(_ question: QuestionData, term: String?, picked: Int?,
                           itemID: Int, showsExplanation: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            StemCard {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 10) {
                        BlueChip(text: term ?? "Quick check", ink: Palette.textPrimary, fill: Palette.cardSunken)
                        Spacer(minLength: 0)
                        if term != nil {
                            Text("Quick check")
                                .font(.appFootnote)
                                .foregroundStyle(Palette.textSecondary)
                        }
                    }
                    Text(question.text)
                        .font(.appStem)
                        .lineSpacing(4)
                        .foregroundStyle(Palette.textPrimary)
                }
            }
            VStack(spacing: picked == nil ? 8 : 5) {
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
                        .foregroundStyle(.white)
                    if showsExplanation, !question.explanation.isEmpty {
                        Text(question.explanation)
                            .font(.appCallout)
                            .foregroundStyle(Palette.heroText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.top, 4)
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
        return VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 0)
            HeroLabel("Set done")
            TwoTone.hero("\(concepts)", concepts == 1 ? "concept" : "concepts", size: 96)
                .padding(.top, 2)
            if !checks.isEmpty {
                Text("Quick checks: \(right) of \(checks.count) right")
                    .font(.appBody)
                    .foregroundStyle(Palette.heroText)
                    .padding(.top, 8)
                SegmentBar(total: checks.count, done: right, height: 8)
                    .padding(.top, 16)
            }
            Spacer(minLength: 24)
            WhiteButton(title: "Start another set", arrow: true) { startSet() }
                .padding(.bottom, 12)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    // MARK: - Actions

    private func actions(_ concept: Concept) -> some View {
        ConceptFeedActions(
            isLiked: store.settings.likedConceptIDs.contains(concept.id),
            isSaved: store.settings.savedConceptIDs.contains(concept.id),
            onLike: { toggle(concept.id, in: \.likedConceptIDs) },
            onSave: { toggle(concept.id, in: \.savedConceptIDs) },
            onRead: { openPage = concept })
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
