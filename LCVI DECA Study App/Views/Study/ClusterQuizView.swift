//
//  ClusterQuizView.swift
//  LCVI DECA Study App
//
//  The cluster and event quizzes share their result screens. Onboarding runs
//  them together; Study and Settings offer each quiz in its own place.
//  Scoring lives in `ClusterQuiz` and `EventQuiz`; this file only draws it.
//
//  Presented as a cover from onboarding, Settings and Study. It claims neither
//  overlay layer (§4): nothing in it celebrates or earns coins.
//

import SwiftUI

struct ClusterQuizView: View {
    enum Flow {
        case combined
        case clusterOnly
        case eventOnly(currentCluster: DECACluster?)
    }

    let flow: Flow
    /// Called once, with the cluster and the event if one was chosen. The quiz
    /// writes nothing itself, so closing it part-way changes nothing.
    let onFinish: (DECACluster, DECAEvent?) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.glassReduceMotion) private var reduceMotion

    private enum Stage: Hashable {
        case eventClusterChoice
        case cluster(Int)
        case clusterResults
        case event(Int)
        case eventResults
    }

    @State private var stage: Stage = .cluster(0)

    init(flow: Flow, onFinish: @escaping (DECACluster, DECAEvent?) -> Void) {
        self.flow = flow
        self.onFinish = onFinish
        if case .eventOnly = flow {
            _stage = State(initialValue: .eventClusterChoice)
        }
    }

    private var offersEventAfterCluster: Bool {
        if case .combined = flow { return true }
        return false
    }

    private var currentEventCluster: DECACluster? {
        if case .eventOnly(let cluster) = flow { return cluster }
        return nil
    }

    private var highlightedEventCluster: DECACluster? {
        eventCluster ?? currentEventCluster
    }
    /// +1 moves forward and -1 moves back, which sets the transition direction.
    @State private var direction: CGFloat = 1
    @State private var clusterPicks = [Int?](repeating: nil, count: ClusterQuiz.count)
    @State private var clusterMatches: [ClusterQuiz.Match] = []
    @State private var chosenCluster: DECACluster?
    /// The cluster `eventPicks` were answered for. Going back and choosing a
    /// different cluster starts the event questions over.
    @State private var eventCluster: DECACluster?
    @State private var eventPicks: [Int?] = []
    @State private var eventMatches: [EventQuiz.Match] = []
    @State private var chosenEventCode: String?
    /// Holds off a second tap during the beat that shows which answer landed.
    @State private var advancing = false
    /// Each stage's heading binds to its own value, so VoiceOver lands on the
    /// new heading even while the outgoing page is still on screen.
    @AccessibilityFocusState private var focusedStage: Stage?

    var body: some View {
        VStack(spacing: 0) {
            topBar
                .padding(.horizontal, Metrics.gutter)
                .padding(.top, 10)

            ZStack {
                stageContent
                    .id(stage)
                    .transition(stageTransition)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(reduceMotion ? .easeOut(duration: 0.18) : Motion.page, value: stage)
        }
        .appCanvas()
        // A cover has no tab bar to clear, whatever the presenter reports.
        .environment(\.bottomBarInset, 0)
        .onChange(of: stage) { newStage in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { focusedStage = newStage }
        }
    }

    // MARK: - Chrome

    private var topBar: some View {
        HStack(spacing: 12) {
            if stage != .cluster(0) && stage != .eventClusterChoice {
                Button {
                    Haptics.tap()
                    goBack()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Palette.textSecondary)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(Palette.cardSunken))
                        .hitTarget()
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Back")
            }

            HStack(spacing: 5) {
                ForEach(0..<progress.total, id: \.self) { index in
                    Capsule()
                        .fill(index < progress.filled ? Palette.emphasis : Palette.cardSunken)
                        .frame(height: 3)
                }
            }
            .animation(reduceMotion ? nil : Motion.snappy, value: progress.filled)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(progress.label)

            Button {
                Haptics.tap()
                dismiss()
            } label: {
                Text("Close")
                    .font(.appFootnote.weight(.medium))
                    .foregroundStyle(Palette.textSecondary)
                    .hitTarget()
            }
            .buttonStyle(.plain)
            .accessibilityHint("Leaves the quiz without changing anything")
        }
        .frame(minHeight: 36)
    }

    private var progress: (filled: Int, total: Int, label: String) {
        let events = max(1, eventQuestions.count)
        switch stage {
        case .eventClusterChoice:
            return (0, 1, "Choose a cluster")
        case .cluster(let i):
            return (i + 1, ClusterQuiz.count, "Question \(i + 1) of \(ClusterQuiz.count)")
        case .clusterResults:
            return (ClusterQuiz.count, ClusterQuiz.count, "Your top clusters")
        case .event(let i):
            return (i + 1, events, "Event question \(i + 1) of \(events)")
        case .eventResults:
            return (events, events, "Your top events")
        }
    }

    private var stageTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .move(edge: direction > 0 ? .trailing : .leading).combined(with: .opacity),
            removal: .move(edge: direction > 0 ? .leading : .trailing).combined(with: .opacity)
        )
    }

    // MARK: - Stages

    @ViewBuilder
    private var stageContent: some View {
        switch stage {
        case .eventClusterChoice:
            eventClusterChoicePage
        case .cluster(let index):
            questionPage(eyebrow: "Question \(index + 1) of \(ClusterQuiz.count)",
                         step: ClusterQuiz.step(index),
                         detail: index == 0
                            ? "Pick the answer that sounds most like you. There are no wrong answers."
                            : nil,
                         selected: clusterPicks[index]) { pickCluster($0, at: index) }
        case .clusterResults:
            clusterResultsPage
        case .event(let index):
            if let cluster = eventCluster, eventQuestions.indices.contains(index) {
                questionPage(eyebrow: "\(Self.name(cluster)) · Question \(index + 1) of \(eventQuestions.count)",
                             step: EventQuiz.step(eventQuestions[index], cluster: cluster),
                             detail: index == 0
                                ? "A few questions about how you'd like to compete."
                                : nil,
                             selected: eventPicks.indices.contains(index) ? eventPicks[index] : nil) {
                    pickEvent($0, at: index)
                }
            }
        case .eventResults:
            eventResultsPage
        }
    }

    private func questionPage(eyebrow: String,
                              step: QuizStep,
                              detail: String?,
                              selected: Int?,
                              onPick: @escaping (Int) -> Void) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                heading(eyebrow: eyebrow, title: step.prompt, detail: detail)

                VStack(spacing: 10) {
                    ForEach(Array(step.options.enumerated()), id: \.offset) { index, option in
                        optionRow(option, selected: selected == index) { onPick(index) }
                            .appearIn(index + 1)
                    }
                }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.top, 24)
            .padding(.bottom, 30)
        }
    }

    // MARK: Cluster results

    private var clusterResultsPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.stackSpacing) {
                heading(eyebrow: "Your results",
                        title: clusterMatches.count == 1 ? "Your best cluster" : "Your top \(clusterMatches.count) clusters",
                        detail: "Tap the one you want to study. You can change it later in Settings.")
                    .padding(.bottom, 8)

                ForEach(Array(clusterMatches.enumerated()), id: \.element.id) { index, match in
                    clusterCard(match, rank: index + 1)
                        .appearIn(index + 1)
                }

                if let cluster = chosenCluster {
                    if offersEventAfterCluster {
                        eventOffer(for: cluster)
                            .padding(.top, 18)
                            .appearIn(4)
                    } else {
                        PrimaryButton(title: "Use \(Self.name(cluster))", systemImage: "checkmark") {
                            finish(cluster, nil)
                        }
                        .padding(.top, 18)
                        .appearIn(4)
                    }
                }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.top, 24)
            .padding(.bottom, 30)
        }
    }

    private func clusterCard(_ match: ClusterQuiz.Match, rank: Int) -> some View {
        let selected = chosenCluster == match.cluster
        return Button {
            guard !selected else { return }
            Haptics.select()
            withAnimation(reduceMotion ? nil : Motion.snappy) { chosenCluster = match.cluster }
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    Image(systemName: match.cluster.symbol)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Palette.accent)
                        .frame(width: 38, height: 38)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Palette.accent.opacity(selected ? 0.2 : 0.12))
                        )
                        .decorative()

                    VStack(alignment: .leading, spacing: 2) {
                        Text("#\(rank) · \(match.percent)% match")
                            .font(.appCaptionBold)
                            .foregroundStyle(Palette.textSecondary)
                        Text(match.cluster.displayName)
                            .font(.appHeadline)
                            .foregroundStyle(Palette.textPrimary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 4)

                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 20))
                        .foregroundStyle(selected ? Palette.accent : Palette.strokeStrong)
                        .decorative()
                }

                Text(match.cluster.blurb)
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                if let why = Self.reasonLine(match.reasons) {
                    Text(why)
                        .font(.appCaption)
                        .foregroundStyle(Palette.textPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardBackground(selected: selected))
            .overlay { selectionOutline(selected) }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle(scale: 0.985, haptic: false))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Number \(rank), \(match.cluster.displayName), \(match.percent) percent match. \(match.cluster.blurb) \(Self.reasonLine(match.reasons) ?? "")")
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    /// `shortName` abbreviates one cluster to fit a chip ("Business Mgmt"). A
    /// sentence has room for the word.
    private static func name(_ cluster: DECACluster) -> String {
        cluster == .businessManagement ? "Business Management" : cluster.shortName
    }

    /// "You picked “A” and “B”." At most two, which is all `reasons` holds.
    private static func reasonLine(_ reasons: [String]) -> String? {
        let quoted = reasons.map { "“\($0)”" }
        switch quoted.count {
        case 0:  return nil
        case 1:  return "You picked \(quoted[0])."
        default: return "You picked \(quoted[0]) and \(quoted[1])."
        }
    }

    /// The question the brief asked for: carry on to an event, or stop here.
    private func eventOffer(for cluster: DECACluster) -> some View {
        let count = EventQuiz.questions(for: cluster).count
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Find your event in \(Self.name(cluster))?")
                    .font(.appSectionTitle)
                    .foregroundStyle(Palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(count) more questions. Glass will suggest the events in \(Self.name(cluster)) that fit you best.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            PrimaryButton(title: "Find my event", systemImage: "arrow.right") {
                startEventQuiz(for: cluster)
            }
            SecondaryButton(title: "Just use \(Self.name(cluster))") {
                finish(cluster, nil)
            }
        }
    }

    // MARK: Event quiz

    private var eventClusterChoicePage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.stackSpacing) {
                heading(eyebrow: "Event quiz", title: "Choose a cluster",
                        detail: "Event suggestions are based on the cluster you choose.")
                    .padding(.bottom, 8)

                ForEach(DECACluster.allCases) { cluster in
                    Button {
                        Haptics.select()
                        chosenCluster = cluster
                        startEventQuiz(for: cluster)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: cluster.symbol)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(Palette.accent)
                                .frame(width: 38, height: 38)
                                .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(Palette.accentSoft))
                                .decorative()

                            Text(cluster.displayName)
                                .font(.appCallout.weight(.medium))
                                .foregroundStyle(Palette.textPrimary)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)

                            Spacer(minLength: 4)

                            Image(systemName: "arrow.right")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Palette.textSecondary)
                                .decorative()
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, minHeight: Metrics.rowMinHeight,
                               alignment: .leading)
                        .background(cardBackground(selected: highlightedEventCluster == cluster))
                        .overlay { selectionOutline(highlightedEventCluster == cluster) }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableButtonStyle(scale: 0.985, haptic: false))
                    .accessibilityHint(highlightedEventCluster == cluster
                        ? "Selected cluster. Starts its event questions."
                        : "Starts the event questions for this cluster.")
                }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.top, 24)
            .padding(.bottom, 30)
        }
    }

    // MARK: Event results

    private var eventResultsPage: some View {
        let cluster = eventCluster ?? chosenCluster ?? .marketing
        let chosen = eventMatches.first { $0.event.code == chosenEventCode }
        return ScrollView {
            VStack(alignment: .leading, spacing: Metrics.stackSpacing) {
                heading(eyebrow: cluster.displayName,
                        title: eventMatches.count == 1 ? "Your best event" : "Your top \(eventMatches.count) events",
                        detail: "Tap the one you want to prepare for.")
                    .padding(.bottom, 8)

                ForEach(Array(eventMatches.enumerated()), id: \.element.id) { index, match in
                    eventCard(match, rank: index + 1)
                        .appearIn(index + 1)
                }

                VStack(spacing: 10) {
                    if let chosen {
                        PrimaryButton(title: "Use \(chosen.event.code)", systemImage: "checkmark") {
                            finish(cluster, chosen.event)
                        }
                    }
                    SecondaryButton(title: "Decide my event later") {
                        finish(cluster, nil)
                    }
                }
                .padding(.top, 18)
                .appearIn(4)

                Text("Event rules can change between seasons. Check your event with your chapter advisor before you register.")
                    .font(.appCaption)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.top, 24)
            .padding(.bottom, 30)
        }
    }

    private func eventCard(_ match: EventQuiz.Match, rank: Int) -> some View {
        let selected = chosenEventCode == match.event.code
        return Button {
            guard !selected else { return }
            Haptics.select()
            withAnimation(reduceMotion ? nil : Motion.snappy) { chosenEventCode = match.event.code }
        } label: {
            VStack(alignment: .leading, spacing: 9) {
                HStack(alignment: .top, spacing: 10) {
                    Text(match.event.code)
                        .font(.appCaptionBold)
                        .foregroundStyle(Palette.canvas)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Palette.accent))

                    Text(match.event.name)
                        .font(.appHeadline)
                        .foregroundStyle(Palette.textPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 4)

                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 20))
                        .foregroundStyle(selected ? Palette.accent : Palette.strokeStrong)
                        .decorative()
                }

                Text(match.event.formatSummary)
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                if !match.reasons.isEmpty {
                    Text("Matches: " + match.reasons.joined(separator: " · "))
                        .font(.appCaption)
                        .foregroundStyle(Palette.textPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardBackground(selected: selected))
            .overlay { selectionOutline(selected) }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle(scale: 0.985, haptic: false))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Number \(rank), \(match.event.name), \(match.event.code). \(match.event.formatSummary) \(match.reasons.isEmpty ? "" : "Matches " + match.reasons.joined(separator: ", ") + ".")")
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    // MARK: - Shared pieces

    private func heading(eyebrow: String, title: String, detail: String?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(eyebrow)
                .font(.appCaptionBold)
                .tracking(1.2)
                .foregroundStyle(Palette.textSecondary)
            Text(title)
                .font(.appTitle)
                .foregroundStyle(Palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($focusedStage, equals: stage)
            if let detail {
                Text(detail)
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func optionRow(_ text: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text(text)
                    .font(.appCallout.weight(selected ? .semibold : .regular))
                    .foregroundStyle(Palette.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20))
                    .foregroundStyle(selected ? Palette.accent : Palette.strokeStrong)
                    .decorative()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: Metrics.rowMinHeight, alignment: .leading)
            .background(cardBackground(selected: selected, radius: Metrics.controlRadius))
            .overlay { selectionOutline(selected, radius: Metrics.controlRadius) }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle(scale: 0.985, haptic: false))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func cardBackground(selected: Bool, radius: CGFloat = 18) -> some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(selected ? Palette.accentSoft : Palette.card)
            .shadow(color: Palette.shadow.opacity(selected ? 0 : 0.05), radius: 12, y: 5)
    }

    /// An outline means a choice has been made, the same rule as everywhere
    /// else in the app, so only the chosen row carries one.
    @ViewBuilder
    private func selectionOutline(_ selected: Bool, radius: CGFloat = 18) -> some View {
        if selected {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(Palette.accent, lineWidth: 2)
        }
    }

    // MARK: - Flow

    private var eventQuestions: [EventQuiz.Question] {
        // A closure rather than `map(EventQuiz.questions(for:))`: the bare
        // method reference is treated as nonisolated and warns.
        eventCluster.map { EventQuiz.questions(for: $0) } ?? []
    }

    private func go(to next: Stage, forward: Bool = true) {
        direction = forward ? 1 : -1
        withAnimation(reduceMotion ? .easeOut(duration: 0.18) : Motion.page) { stage = next }
    }

    /// Shows the tapped answer for a beat before the page moves, so the
    /// student sees their choice register rather than the screen jumping.
    private func advance(_ next: @escaping () -> Void) {
        advancing = true
        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0.12 : 0.3)) {
            advancing = false
            next()
        }
    }

    private func pickCluster(_ option: Int, at index: Int) {
        guard !advancing else { return }
        Haptics.select()
        withAnimation(reduceMotion ? nil : Motion.quick) { clusterPicks[index] = option }
        advance {
            if index + 1 < ClusterQuiz.count {
                go(to: .cluster(index + 1))
            } else {
                showClusterResults()
            }
        }
    }

    private func showClusterResults() {
        // A cluster nothing pointed at is not a match. It happens in 4 of the
        // 65,536 possible answer sets, and "#3 · 0% match" says nothing.
        clusterMatches = ClusterQuiz.rank(clusterPicks).prefix(3).filter { $0.score > 0 }
        // Keep a choice made on an earlier visit if it is still in the three.
        if chosenCluster == nil || !clusterMatches.contains(where: { $0.cluster == chosenCluster }) {
            chosenCluster = clusterMatches.first?.cluster
        }
        Haptics.success()
        go(to: .clusterResults)
    }

    private func startEventQuiz(for cluster: DECACluster) {
        if eventCluster != cluster {
            eventCluster = cluster
            eventPicks = Array(repeating: nil, count: EventQuiz.questions(for: cluster).count)
            chosenEventCode = nil
        }
        go(to: .event(0))
    }

    private func pickEvent(_ option: Int, at index: Int) {
        guard !advancing, eventPicks.indices.contains(index), let cluster = eventCluster else { return }
        Haptics.select()
        withAnimation(reduceMotion ? nil : Motion.quick) { eventPicks[index] = option }
        advance {
            if index + 1 < eventPicks.count {
                go(to: .event(index + 1))
            } else {
                eventMatches = Array(EventQuiz.rank(cluster: cluster, picks: eventPicks).prefix(3))
                if chosenEventCode == nil || !eventMatches.contains(where: { $0.event.code == chosenEventCode }) {
                    chosenEventCode = eventMatches.first?.event.code
                }
                Haptics.success()
                go(to: .eventResults)
            }
        }
    }

    private func goBack() {
        guard !advancing else { return }
        switch stage {
        case .eventClusterChoice:
            break
        case .cluster(let index):
            if index > 0 { go(to: .cluster(index - 1), forward: false) }
        case .clusterResults:
            go(to: .cluster(ClusterQuiz.count - 1), forward: false)
        case .event(let index):
            if index > 0 {
                go(to: .event(index - 1), forward: false)
            } else if case .eventOnly = flow {
                go(to: .eventClusterChoice, forward: false)
            } else {
                go(to: .clusterResults, forward: false)
            }
        case .eventResults:
            go(to: .event(max(0, eventQuestions.count - 1)), forward: false)
        }
    }

    private func finish(_ cluster: DECACluster, _ event: DECAEvent?) {
        Haptics.success()
        onFinish(cluster, event)
        dismiss()
    }
}

// MARK: - Prompt

extension View {
    /// What "I haven't decided yet" asks. Shared so onboarding and Settings
    /// cannot word it differently.
    func clusterQuizPrompt(isPresented: Binding<Bool>, onStart: @escaping () -> Void) -> some View {
        alert("Take a short quiz?", isPresented: isPresented) {
            Button("Take the quiz") {
                // Let the alert finish leaving first. On iOS 16 a cover
                // presented during an alert's dismissal can be dropped.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: onStart)
            }
            Button("Not now", role: .cancel) {}
        } message: {
            Text("Answer 8 short questions to see your top 3 clusters. Until you choose, practice mixes all six.")
        }
    }
}

// MARK: - Entry card

/// Offers either quiz on Study or in its Settings section.
struct QuizEntryCard: View {
    var title: String = "Find your cluster"
    let detail: String
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Image(systemName: "checklist")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Palette.canvas)
                        .frame(width: 42, height: 42)
                        .background(Circle().fill(Palette.canvas.opacity(0.16)))
                        .decorative()

                    Text(title)
                        .font(.appTileTitle)
                        .foregroundStyle(Palette.canvas)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 0)

                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Palette.canvas)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Palette.canvas.opacity(0.16)))
                        .decorative()
                }

                Text(detail)
                    .font(.appCaption)
                    .foregroundStyle(Palette.canvas)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Palette.accent)
                    .shadow(color: Palette.accent.opacity(0.2), radius: 14, y: 7)
            )
        }
        .buttonStyle(PressableButtonStyle(scale: 0.99, haptic: false))
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the quiz")
    }
}
