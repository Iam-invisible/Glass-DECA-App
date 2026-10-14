//
//  OnboardingView.swift
//  LCVI DECA Study App
//
//  Collects the student's exam, event, goals, accessibility choices, reminder
//  settings, appearance and haptic strength. Skip applies the defaults.
//

import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.glassReduceMotion) private var reduceMotion

    // MARK: Acts

    private enum Act: Int, CaseIterable {
        case prologue, tryIt, event, specificEvent, pace, access, coach

        /// The progress track covers the setup chapters, not the prologue.
        static let chapters: [Act] = [.tryIt, .event, .specificEvent, .pace, .access, .coach]
    }

    @State private var act: Act = .prologue
    /// +1 moves forward and -1 moves back, which sets the transition direction.
    @State private var direction: CGFloat = 1

    // MARK: Collected setup (identical to the old flow)

    @State private var track: StudyTrack = .cluster(.marketing)
    @State private var goal = 10
    @State private var wantsReminders = false
    @State private var reminderHour = 18
    @State private var reminderMinute = 30
    @State private var permissionRequested = false
    @State private var permissionGranted = false
    /// Starts at `.system`, which is what `UserSettings` now gives a fresh
    /// install, so the picker and the screen agree from the first frame.
    @State private var appearance: AppearanceMode = .system

    // MARK: Act I state

    @State private var pickedChoice: Int? = nil

    // MARK: Act III state

    @State private var eventCode = ""
    @State private var quickThinkGoal = 1

    // MARK: Cluster quiz

    @State private var showQuizPrompt = false
    @State private var showingQuiz = false

    // MARK: Prologue state

    @State private var prologueLine = 0
    @State private var prologueSequence: Task<Void, Never>?
    private static let prologueLines = [
        "Your competition is coming.",
        "Practice now so you know what to expect.",
        "Let's set up Glass."
    ]

    var body: some View {
        ZStack {
            IntroBackdrop(opacity: 1, drift: true)

            // Match the background light to the selected cluster.
            Circle()
                .fill(track.tint.opacity(act.rawValue >= Act.event.rawValue ? 0.16 : 0))
                .frame(width: 340, height: 340)
                .blur(radius: 70)
                .offset(x: 90, y: -240)
                .animation(reduceMotion ? nil : Motion.gentle, value: track)
                .animation(reduceMotion ? nil : Motion.gentle, value: act)
                .ignoresSafeArea()
                .accessibilityHidden(true)

            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, Metrics.gutter)
                    .padding(.top, 10)

                ZStack {
                    actContent
                        .id(act)
                        .transition(actTransition)
                }
                .animation(reduceMotion ? .easeOut(duration: 0.18) : Motion.page, value: act)
            }
        }
        .clusterQuizPrompt(isPresented: $showQuizPrompt) { showingQuiz = true }
        .fullScreenCover(isPresented: $showingQuiz) {
            ClusterQuizView(flow: .combined) { cluster, event in
                let result = ClusterQuiz.outcome(cluster: cluster, event: event,
                                                 currentEventCode: eventCode)
                withAnimation(reduceMotion ? nil : Motion.gentle) { track = result.track }
                eventCode = result.eventCode
                // Straight on to the event chapter, which shows the event the
                // quiz chose or offers the picked cluster's events.
                go(to: .specificEvent)
            }
        }
    }

    // MARK: - Chrome

    /// Shows setup progress and keeps Skip available on every chapter.
    private var topBar: some View {
        HStack(spacing: 12) {
            if act.rawValue > Act.tryIt.rawValue {
                Button {
                    Haptics.tap()
                    go(to: Act(rawValue: act.rawValue - 1) ?? .tryIt)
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
                ForEach(Act.chapters, id: \.rawValue) { a in
                    Capsule()
                        .fill(a.rawValue <= act.rawValue ? Palette.emphasis : Palette.cardSunken)
                        .frame(height: 3)
                        .animation(reduceMotion ? nil : Motion.snappy, value: act)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Step \(max(act.rawValue, 1)) of \(Act.chapters.count)")

            Button("Skip") {
                Haptics.tap()
                finish()
            }
            .font(.appFootnote.weight(.medium))
            .foregroundStyle(Palette.textTertiary)
            .accessibilityHint("Starts Glass with the default setup. You can change it later in Settings.")
        }
        .frame(minHeight: 36)
    }

    private var actTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .move(edge: direction > 0 ? .trailing : .leading).combined(with: .opacity),
            removal: .move(edge: direction > 0 ? .leading : .trailing).combined(with: .opacity)
        )
    }

    private func go(to next: Act) {
        direction = next.rawValue > act.rawValue ? 1 : -1
        withAnimation(reduceMotion ? .easeOut(duration: 0.18) : Motion.page) { act = next }
    }

    @ViewBuilder
    private var actContent: some View {
        switch act {
        case .prologue: prologueAct
        case .tryIt: tryItAct
        case .event: eventAct
        case .specificEvent: specificEventAct
        case .pace:  paceAct
        case .access: accessAct
        case .coach: coachAct
        }
    }

    // MARK: - Prologue

    /// Plays three timed lines. Tapping advances the sequence, and it also
    /// continues automatically.
    private var prologueAct: some View {
        VStack {
            Spacer()

            // Show the illustration assigned to the previous line.
            ZStack {
                if prologueLine > 0 {
                    prologueScene(for: prologueLine - 1)
                        .id(prologueLine)
                        .transition(reduceMotion ? .opacity
                                    : .opacity.combined(with: .scale(scale: 0.92)))
                }
            }
            .frame(height: 150)
            .animation(reduceMotion ? .easeOut(duration: 0.2) : Motion.gentle, value: prologueLine)

            VStack(spacing: 18) {
                ForEach(Array(Self.prologueLines.enumerated()), id: \.offset) { index, line in
                    if index < prologueLine {
                        Text(line)
                            .font(.appTitle)
                            .foregroundStyle(index == prologueLine - 1
                                             ? Palette.textPrimary : Palette.textTertiary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .transition(reduceMotion ? .opacity
                                        : .opacity.combined(with: .move(edge: .bottom)))
                    }
                }
            }
            .padding(.horizontal, 34)
            .animation(reduceMotion ? .easeOut(duration: 0.2) : Motion.gentle, value: prologueLine)
            Spacer()
            Text("Tap to continue")
                .font(.appCaption)
                .foregroundStyle(Palette.textTertiary)
                .opacity(prologueLine > 0 ? 0.8 : 0)
                .padding(.bottom, 26)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { advancePrologue() }
        .onAppear(perform: runPrologue)
        .onDisappear { prologueSequence?.cancel() }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Self.prologueLines.joined(separator: " "))
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Double tap to continue")
    }

    private func runPrologue() {
        guard prologueSequence == nil else { return }
        prologueSequence = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 650_000_000)
            while prologueLine < Self.prologueLines.count {
                guard !Task.isCancelled else { return }
                prologueLine += 1
                // Long enough for the line's scene to play out underneath it.
                try? await Task.sleep(nanoseconds: 2_800_000_000)
            }
            guard !Task.isCancelled else { return }
            try? await Task.sleep(nanoseconds: 500_000_000)
            go(to: .tryIt)
        }
    }

    @ViewBuilder
    private func prologueScene(for index: Int) -> some View {
        switch index {
        case 0:  PodiumScene()
        case 1:  JourneyScene()
        default: LoopScene()
        }
    }

    private func advancePrologue() {
        Haptics.tap()
        if prologueLine >= Self.prologueLines.count {
            prologueSequence?.cancel()
            go(to: .tryIt)
        } else {
            // Jump the sequence forward; the running task keeps pacing the
            // lines that remain.
            prologueLine += 1
            if prologueLine >= Self.prologueLines.count {
                prologueSequence?.cancel()
                prologueSequence = Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 1_600_000_000)
                    guard !Task.isCancelled else { return }
                    go(to: .tryIt)
                }
            }
        }
    }

    // MARK: - Act I · Try it

    /// Lets the student answer a sample question before setup begins.
    private var tryItAct: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                chapter("Chapter I", line: "Try a question.",
                        detail: "Answer one now. This is what practice in Glass looks like.")

                demoCard.appearBeat(1.1)

                if pickedChoice != nil {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(pickedChoice == Self.demoCorrect
                             ? "After each answer, Glass shows whether you were right and explains why. You can also take timed cluster exams and practise roleplays."
                             : "A wrong answer does not cost you progress. Glass adds it to your Mistake Notebook and brings it back later for another try.")
                            .font(.appFootnote)
                            .foregroundStyle(Palette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)

                        // No figure: this sample is not recorded, so it pays
                        // nothing, and "+3" over a balance of 0 would be false.
                        HStack(alignment: .top, spacing: 10) {
                            CoinToken(size: 18)
                                .decorative()
                            // "Practice": a cluster exam pays nothing per answer (§6a).
                            Text("In the app, every practice answer earns coins, and a correct one earns more. Spend them in the Shop on colour themes and app icons.")
                                .font(.appFootnote)
                                .foregroundStyle(Palette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        PrimaryButton(title: "Set up Glass", systemImage: "arrow.right") {
                            go(to: .event)
                        }
                    }
                    .transition(reduceMotion ? .opacity
                                : .opacity.combined(with: .move(edge: .bottom)))
                }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.top, 18)
            .padding(.bottom, 30)
            .animation(reduceMotion ? nil : Motion.gentle, value: pickedChoice)
        }
    }

    // Keep this sample independent of the database so onboarding always works.
    private static let demoQuestion = "A sportswear brand divides its market into groups aged 13–18, 19–34, and 35+. Which segmentation base is being used?"
    private static let demoChoices = ["Psychographic", "Geographic", "Demographic", "Behavioural"]
    private static let demoCorrect = 2
    private static let demoExplanation = "Age is a demographic variable. Other demographic variables include income, gender and education. Psychographic segmentation uses lifestyle and values, geographic segmentation uses location, and behavioural segmentation uses purchase patterns."

    private var demoCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 6) {
                Image(systemName: "megaphone.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Palette.accent)
                Text("Sample · Marketing")
                    .font(.appCaptionBold)
                    .foregroundStyle(Palette.textSecondary)
            }

            Text(Self.demoQuestion)
                .font(.appQuestion)
                .foregroundStyle(Palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 8) {
                ForEach(Self.demoChoices.indices, id: \.self) { index in
                    demoChoice(index)
                }
            }

            if pickedChoice != nil {
                VStack(alignment: .leading, spacing: 5) {
                    Text(pickedChoice == Self.demoCorrect ? "Correct" : "Not quite. The answer is Demographic.")
                        .font(.appHeadline)
                        .foregroundStyle(pickedChoice == Self.demoCorrect ? Palette.success : Palette.danger)
                    Text(Self.demoExplanation)
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .transition(reduceMotion ? .opacity
                            : .opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .appCard(padding: 17)
    }

    private func demoChoice(_ index: Int) -> some View {
        let answered = pickedChoice != nil
        let isCorrect = index == Self.demoCorrect
        let isPicked = index == pickedChoice

        let tint: Color = !answered ? Palette.stroke
            : isCorrect ? Palette.success
            : isPicked ? Palette.danger
            : Palette.stroke

        return Button {
            guard pickedChoice == nil else { return }
            pickedChoice = index
            if index == Self.demoCorrect {
                Haptics.success()
                SoundEffects.correct()
            } else {
                Haptics.error()
                SoundEffects.wrong()
            }
        } label: {
            HStack(spacing: 10) {
                Text(["A", "B", "C", "D"][index])
                    .font(.appCaptionBold)
                    .foregroundStyle(Palette.textTertiary)
                Text(Self.demoChoices[index])
                    .font(.appCallout.weight(answered && isCorrect ? .semibold : .regular))
                    .foregroundStyle(Palette.textPrimary)
                Spacer(minLength: 0)
                if answered && (isCorrect || isPicked) {
                    Image(systemName: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(isCorrect ? Palette.success : Palette.danger)
                }
            }
            .padding(.vertical, 11)
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                    .fill(answered && isCorrect ? Palette.successSoft
                          : answered && isPicked ? Palette.dangerSoft
                          : Palette.cardSunken)
            )
            .overlay {
                if answered && (isCorrect || isPicked) {
                    RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                        .strokeBorder(tint, lineWidth: 2)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(answered)
        .animation(reduceMotion ? nil : Motion.snappy, value: pickedChoice)
        .accessibilityLabel(Self.demoChoices[index])
    }

    // MARK: - Act II · Your event

    private var eventAct: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                chapter("Chapter II", line: "Pick your exam.",
                        detail: "Choose the exam for your event. Principles events use Business Administration Core. Prepared written events use Ontario Prepared. Not sure yet? The last option offers a short quiz. You can change this later in Settings.")

                VStack(spacing: 8) {
                    ForEach(Array(StudyTrack.allTracks.enumerated()), id: \.element) { index, item in
                        if index == DECACluster.allCases.count {
                            Divider().overlay(Palette.stroke).padding(.vertical, 2)
                        }
                        trackRow(item).appearBeat(0.75 + Double(index) * 0.09, distance: 12)
                    }
                    Divider().overlay(Palette.stroke).padding(.vertical, 2)
                    trackRow(.undecided)
                        .appearBeat(0.75 + Double(StudyTrack.allTracks.count) * 0.09, distance: 12)
                }

                PrimaryButton(title: "Continue", systemImage: "arrow.right") {
                    go(to: .specificEvent)
                }
                .padding(.top, 4)
                .appearBeat(1.4)
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.top, 18)
            .padding(.bottom, 30)
        }
    }

    private func trackRow(_ item: StudyTrack) -> some View {
        let selected = track == item
        return Button {
            Haptics.select()
            withAnimation(reduceMotion ? nil : Motion.quick) { track = item }
            if item == .undecided {
                // An event belongs to a cluster, so it cannot outlive this answer.
                eventCode = ""
                showQuizPrompt = true
            } else if let held = DECAEvents.event(forCode: eventCode), !held.belongs(to: item) {
                // Coming back from Chapter III to pick another exam: the
                // event chosen there must not reach `finish()` beside it.
                eventCode = ""
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: item.symbol)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(selected ? .white : item.tint)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(selected ? item.tint : item.tint.opacity(0.13)))
                Text(item.pickerTitle)
                    .font(.appCallout.weight(selected ? .semibold : .regular))
                    .foregroundStyle(Palette.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 17))
                    .foregroundStyle(selected ? item.tint : Palette.inactive)
            }
            .padding(.vertical, 9)
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                    .fill(selected ? Palette.accentSoft : Palette.cardSunken)
            )
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                        .strokeBorder(Palette.accent, lineWidth: 2)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.pickerTitle)
        .accessibilityHint(item == .undecided ? "Offers a short quiz to find your cluster" : "")
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    // MARK: - Act III · Your event, exactly

    /// Uses the event format to show the relevant practice tools and note any
    /// difference between regional and provincial competition.
    private var specificEventAct: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                chapter("Chapter III", line: "Pick your event.",
                        detail: "Enter your event code or choose one below. Glass checks whether it includes an exam, a roleplay or a prepared presentation, then shows the right practice tools. Some formats change between regionals and provincials.")

                EventPicker(eventCode: $eventCode,
                            cluster: track.selectionCluster,
                            onSelectEvent: { event in
                                withAnimation(reduceMotion ? nil : Motion.gentle) {
                                    track = event.recommendedStudyTrack
                                }
                            }) { newCluster in
                    // Change clusters only after the student accepts the prompt.
                    withAnimation(reduceMotion ? nil : Motion.gentle) { track = .cluster(newCluster) }
                }
                .appearBeat(0.8)

                PrimaryButton(title: eventCode.isEmpty ? "Decide later" : "Continue",
                              systemImage: "arrow.right") {
                    go(to: .pace)
                }
                .padding(.top, 4)
                .appearBeat(1.2)
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.top, 18)
            .padding(.bottom, 30)
        }
    }

    // MARK: - Act IV · Your pace

    /// Uses the same arc the Study screen opens on, so the goal a student sets
    /// here is the one they meet there.
    private var paceAct: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                chapter("Chapter IV", line: "Set a daily goal.",
                        detail: "Start with ten questions a day, or choose your own goal. The arc at the top of the Study screen fills as you answer.")

                VStack(spacing: 14) {
                    // Bottom-aligned under the arc's cropped centreline, as
                    // `DailyProgressHero` sets it.
                    ZStack(alignment: .bottom) {
                        DayArc(progress: Double(min(goal, 30)) / 30.0,
                               tint: Palette.accent,
                               diameter: 200, lineWidth: 14)
                        VStack(spacing: 0) {
                            CountingNumber(value: Double(goal),
                                           font: .appDisplay(52),
                                           color: Palette.textPrimary)
                            Text("a day")
                                .font(.appCaption)
                                .foregroundStyle(Palette.textSecondary)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    // The arc's round caps paint half a line width below it.
                    .padding(.bottom, 8)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(goal) questions a day")

                    HStack(spacing: 8) {
                        ForEach([5, 10, 20, 30], id: \.self) { value in
                            goalChip(value)
                        }
                    }

                    AppStepper(value: $goal, in: 1...100) {
                        Text("Fine-tune")
                            .font(.appCaption)
                            .foregroundStyle(Palette.textSecondary)
                    }
                }
                .appCard(padding: 17)
                .appearBeat(0.8)

                // Offer this goal only when the selected event includes a roleplay.
                if DECAEvents.event(forCode: eventCode)?.hasAnyRoleplay ?? true {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Quick Think goal")
                            .font(.appCallout.weight(.medium))
                            .foregroundStyle(Palette.textPrimary)
                        // Matches QuickThinkView's two-minute clock.
                        Text("One scenario and two minutes to answer it. Practice for the roleplay part of your event.")
                            .font(.appCaption)
                            .foregroundStyle(Palette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 8) {
                            ForEach(1...4, id: \.self) { value in
                                quickThinkChip(value)
                            }
                        }
                    }
                    .appCard(padding: 17)
                    .appearBeat(1.0)
                }

                PrimaryButton(title: "Continue", systemImage: "arrow.right") {
                    go(to: .access)
                }
                .padding(.top, 4)
                .appearBeat(1.35)
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.top, 18)
            .padding(.bottom, 30)
        }
    }

    private func quickThinkChip(_ value: Int) -> some View {
        let selected = quickThinkGoal == value
        return Button {
            Haptics.select()
            withAnimation(reduceMotion ? nil : Motion.snappy) { quickThinkGoal = value }
        } label: {
            Text("\(value)")
                .font(.appFootnote.weight(.semibold))
                .foregroundStyle(selected ? Palette.canvas : Palette.textPrimary)
                .frame(maxWidth: .infinity)
                .relaxedFrame(height: 40)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(selected ? Palette.emphasis : Palette.cardSunken)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(value) Quick Think\(value == 1 ? "" : "s") a day")
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    private func goalChip(_ value: Int) -> some View {
        let selected = goal == value
        return Button {
            Haptics.select()
            withAnimation(reduceMotion ? nil : Motion.snappy) { goal = value }
        } label: {
            Text("\(value)")
                .font(.appFootnote.weight(.semibold))
                .foregroundStyle(selected ? Palette.canvas : Palette.textPrimary)
                .frame(maxWidth: .infinity)
                .relaxedFrame(height: 40)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(selected ? Palette.textPrimary : Palette.cardSunken)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(value) questions a day")
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    // MARK: - Act V · How it reads

    /// Exposes the app-specific accessibility choices during setup. Each
    /// control updates `store.settings` immediately so the screen previews it.
    private var accessAct: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                chapter("Chapter V", line: "Make it easier to read.",
                        detail: "Glass follows your iPhone's accessibility settings. These extra options apply only to Glass, and you can change them later in Settings.")

                VStack(alignment: .leading, spacing: 8) {
                    Text("Text size")
                        .font(.appBodyMedium)
                        .foregroundStyle(Palette.textPrimary)
                    Text("The smallest size Glass will use. A larger size set in iOS still wins.")
                        .font(.appCaption)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    AppSegmentedPicker("Text size",
                                       selection: Binding(get: { store.settings.appTextSize },
                                                          set: { store.settings.appTextSize = $0 }),
                                       options: AppTextSize.allCases) { $0.title }
                }
                .appCard(padding: 17)
                .appearBeat(0.8)

                VStack(spacing: 13) {
                    onboardingSwitch(isOn: Binding(get: { store.settings.prefersReducedMotion },
                                                   set: { store.settings.prefersReducedMotion = $0 }),
                                     title: "Reduce motion",
                                     detail: "Uses fades instead of sliding transitions.")

                    Divider().overlay(Palette.stroke)

                    onboardingSwitch(isOn: Binding(get: { store.settings.prefersSymbolMarks },
                                                   set: { store.settings.prefersSymbolMarks = $0 }),
                                     title: "Mark the exam grid with symbols",
                                     detail: "Adds a flag or a checkmark to flagged and answered questions in the cluster exam's grid.")

                    Divider().overlay(Palette.stroke)

                    onboardingSwitch(isOn: Binding(get: { store.settings.prefersPlainBackground },
                                                   set: { store.settings.prefersPlainBackground = $0 }),
                                     title: "Plain background",
                                     detail: "Removes the grain and background glow.")

                    Divider().overlay(Palette.stroke)

                    onboardingSwitch(isOn: Binding(get: { store.settings.prefersLargerTapTargets },
                                                   set: { store.settings.prefersLargerTapTargets = $0 }),
                                     title: "Bigger tap targets",
                                     detail: "Makes controls easier to tap without changing their layout.")
                }
                .appCard(padding: 17)
                .appearBeat(0.95)

                PrimaryButton(title: "Continue", systemImage: "arrow.right") {
                    go(to: .coach)
                }
                .padding(.top, 4)
                .appearBeat(1.2)
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.top, 18)
            .padding(.bottom, 30)
        }
    }

    private func onboardingSwitch(isOn: Binding<Bool>, title: String, detail: String) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.appBodyMedium)
                    .foregroundStyle(Palette.textPrimary)
                Text(detail)
                    .font(.appCaption)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Act VI · Your coach

    private var coachAct: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                chapter("Chapter VI", line: "Finish setting up.",
                        detail: "Turn on a daily reminder if you want one. It stays quiet on days you have already hit your goal. You can change any of this later in Settings.")

                VStack(spacing: 13) {
                    Toggle(isOn: $wantsReminders) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Remind me daily")
                                .font(.appBodyMedium)
                                .foregroundStyle(Palette.textPrimary)
                            Text(permissionRequested && !permissionGranted
                                 ? "Notifications are turned off in iOS Settings."
                                 : "You'll be asked for permission once.")
                                .font(.appCaption)
                                .foregroundStyle(permissionRequested && !permissionGranted
                                                 ? Palette.danger : Palette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .onChange(of: wantsReminders) { newValue in
                        guard newValue else { return }
                        Task {
                            permissionGranted = await store.notifications.requestAuthorization()
                            permissionRequested = true
                            if !permissionGranted { wantsReminders = false }
                        }
                    }

                    if wantsReminders {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("What time?")
                                .font(.appCaption)
                                .foregroundStyle(Palette.textSecondary)
                            HStack(spacing: 8) {
                                timeChip(16, 0)
                                timeChip(17, 30)
                                timeChip(18, 30)
                                timeChip(20, 0)
                            }
                        }
                        .transition(.opacity)
                    }
                }
                .appCard(padding: 17)
                .animation(reduceMotion ? nil : Motion.snappy, value: wantsReminders)
                .appearBeat(0.8)

                // Default to the iPhone setting, but let the student choose an
                // app-specific appearance.
                VStack(alignment: .leading, spacing: 8) {
                    Text("Appearance")
                        .font(.appBodyMedium)
                        .foregroundStyle(Palette.textPrimary)
                    Text("System matches your iPhone's appearance setting. More colour themes are in the Shop.")
                        .font(.appCaption)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    AppSegmentedPicker("Appearance",
                                       selection: $appearance,
                                       options: AppearanceMode.allCases) { $0.title }
                }
                .appCard(padding: 17)
                .appearBeat(0.9)
                // Apply the choice immediately so this screen previews it.
                .onChange(of: appearance) { newValue in
                    store.settings.appearance = newValue
                }

                // Writes straight through, like the appearance picker, and
                // plays a correct answer at the new strength so choosing is
                // feeling. The delay keeps it apart from the picker's own tick.
                VStack(alignment: .leading, spacing: 8) {
                    Text("Haptics")
                        .font(.appBodyMedium)
                        .foregroundStyle(Palette.textPrimary)
                    Text("How strong vibrations feel when you tap and answer. Pick one to feel it.")
                        .font(.appCaption)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    AppSegmentedPicker("Haptic strength",
                                       selection: Binding(get: { store.settings.hapticStrength },
                                                          set: {
                                                              store.settings.hapticStrength = $0
                                                              DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                                                                  Haptics.success()
                                                              }
                                                          }),
                                       options: HapticStrength.allCases) { $0.title }
                }
                .appCard(padding: 17)
                .appearBeat(0.95)

                AIStatusCard(availability: store.ai.availability)
                    .appearBeat(1.0)

                // Only where Apple's model cannot run. A phone that can, with
                // Apple Intelligence off or still downloading, is not asked to
                // fetch 800 MB it does not need.
                if LocalModelService.isOffered, store.ai.availability == .deviceNotSupported {
                    LocalAICoachCard(service: store.localModel, ai: store.ai)
                        .appCard()
                        .appearBeat(1.15)
                }

                VStack(alignment: .leading, spacing: 10) {
                    FeatureRow(symbol: "lock.shield",
                               title: "No account. No tracking.",
                               detail: "Every question, answer and statistic stays on this phone. Only the optional AI coach download uses the internet.")
                }
                .appCard(padding: 15)
                .appearBeat(1.3)

                PrimaryButton(title: "Start studying", systemImage: "checkmark") {
                    Haptics.success()
                    finish()
                }
                .padding(.top, 4)
                .appearBeat(1.5)
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.top, 18)
            .padding(.bottom, 30)
        }
    }

    private func timeChip(_ hour: Int, _ minute: Int) -> some View {
        let selected = reminderHour == hour && reminderMinute == minute
        return Button {
            Haptics.select()
            withAnimation(reduceMotion ? nil : Motion.quick) {
                reminderHour = hour; reminderMinute = minute
            }
        } label: {
            Text(String(format: "%d:%02d", hour, minute))
                .font(.appFootnote.weight(.semibold))
                .foregroundStyle(selected ? Palette.canvas : Palette.textPrimary)
                .monospacedDigit()
                .frame(maxWidth: .infinity)
                .relaxedFrame(height: 40)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(selected ? Palette.textPrimary : Palette.cardSunken)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(String(format: "%d:%02d", hour, minute))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    // MARK: - Shared act chrome

    /// Draws a numbered chapter heading and its short explanation.
    private func chapter(_ numeral: String, line: String, detail: String) -> some View {
        VStack(spacing: 9) {
            Text(numeral)
                .font(.appCaptionBold)
                .tracking(1.8)
                .foregroundStyle(Palette.textTertiary)
                .appearBeat(0.15)
            Text(line)
                .font(.appTitle)
                .foregroundStyle(Palette.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .appearBeat(0.3)
            Text(detail)
                .font(.appFootnote)
                .foregroundStyle(Palette.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .appearBeat(0.55)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }

    // MARK: - Completion

    private func finish() {
        store.settings.track = track
        store.settings.eventCode = eventCode
        store.settings.quickThinkGoal = quickThinkGoal
        store.settings.dailyGoal = goal
        store.settings.remindersEnabled = wantsReminders && permissionGranted
        store.settings.reminderHour = reminderHour
        store.settings.reminderMinute = reminderMinute
        // Persist the default too. Assigning `appearanceRaw` in `init` does not
        // call `didSet`, so an untouched value would otherwise be lost.
        store.settings.appearance = appearance
        store.settings.hasOnboarded = true
        // Onboarding and the tour already show everything the update list
        // would, so a new student is never asked about it.
        store.settings.seenWhatsNewVersion = WhatsNew.version
        store.refresh()
        Task { await store.syncNotifications() }
        // Open the guide after the Study screen finishes its entrance animation.
        if !store.settings.hasSeenGuide {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                store.showGuide = true
            }
        }
    }
}

// MARK: - Prologue scenes

/// "You've got a competition coming."; a podium rises, gold in the middle.
private struct PodiumScene: View {
    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var up = false

    var body: some View {
        HStack(alignment: .bottom, spacing: 12) {
            step(height: 52, tint: Palette.accent.opacity(0.45), delay: 0.25)
            step(height: 84, tint: Palette.emphasis, delay: 0.05, glows: true)
            step(height: 36, tint: Palette.accent.opacity(0.3), delay: 0.45)
        }
        .frame(maxWidth: .infinity)
        .onAppear {
            guard !reduceMotion else { up = true; return }
            withAnimation(Motion.bouncy) { up = true }
        }
        .accessibilityHidden(true)
    }

    private func step(height: CGFloat, tint: Color, delay: Double, glows: Bool = false) -> some View {
        RoundedRectangle(cornerRadius: 9, style: .continuous)
            .fill(tint)
            .frame(width: 40, height: up ? height : 8)
            .shadow(color: glows ? Palette.emphasis.opacity(up ? 0.55 : 0) : .clear, radius: 10, y: 2)
            .animation(reduceMotion ? nil : Motion.bouncy.delay(delay), value: up)
    }
}

/// "Between now and that day…"; a path draws itself from here to the flag,
/// a point of light travelling its length.
private struct JourneyScene: View {
    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var drawn = false

    private struct HLine: Shape {
        func path(in rect: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: rect.minX, y: rect.midY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            return p
        }
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack(alignment: .leading) {
                // Where the student is standing.
                Circle()
                    .fill(Palette.accent)
                    .frame(width: 9, height: 9)
                    .position(x: 5, y: geo.size.height / 2)

                HLine()
                    .trim(from: 0, to: drawn ? 1 : 0)
                    .stroke(
                        LinearGradient(colors: [Palette.accent, Palette.emphasis],
                                       startPoint: .leading, endPoint: .trailing),
                        style: StrokeStyle(lineWidth: 4, lineCap: .round)
                    )

                // The travelling light; the same motif as the ring's tip.
                Circle()
                    .fill(.white)
                    .frame(width: 7, height: 7)
                    .shadow(color: Palette.emphasis.opacity(0.9), radius: 4)
                    .position(x: drawn ? w - 4 : 5, y: geo.size.height / 2)
                    .opacity(drawn ? 0 : 1)

                // Competition day.
                Image(systemName: "flag.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Palette.emphasis)
                    .position(x: w - 8, y: geo.size.height / 2 - 17)
                    .opacity(drawn ? 1 : 0)
                    .scaleEffect(drawn ? 1 : 0.4, anchor: .bottom)
                    .animation(reduceMotion ? nil : Motion.bouncy.delay(1.35), value: drawn)
            }
        }
        .frame(width: 230, height: 60)
        .frame(maxWidth: .infinity)
        .onAppear {
            guard !reduceMotion else { drawn = true; return }
            withAnimation(.easeInOut(duration: 1.5).delay(0.2)) { drawn = true }
        }
        .accessibilityHidden(true)
    }
}

/// "Let's set up Glass."; the day arc fills to full: the exact gauge the
/// student meets at the top of the Study screen.
private struct LoopScene: View {
    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var filled = false

    var body: some View {
        ZStack(alignment: .bottom) {
            DayArc(progress: filled ? 1 : 0.02,
                   tint: Palette.accent,
                   diameter: 150, lineWidth: 11)
            Image(systemName: "checkmark")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(Palette.success)
                .opacity(filled ? 1 : 0)
                .scaleEffect(filled ? 1 : 0.5)
                .animation(reduceMotion ? nil : Motion.bouncy.delay(1.0), value: filled)
                .padding(.bottom, 4)
        }
        .frame(maxWidth: .infinity)
        .onAppear {
            guard !reduceMotion else { filled = true; return }
            // The ring runs its own spring; this just sets it in motion a
            // breath after the line lands.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { filled = true }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Pieces shared with Settings

struct FeatureRow: View {
    let symbol: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Palette.accent)
                .frame(width: 26, height: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.appCallout.weight(.medium))
                    .foregroundStyle(Palette.textPrimary)
                Text(detail)
                    .font(.appCaption)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Shared by onboarding and Settings so the wording never drifts.
struct AIStatusCard: View {
    let availability: AIAvailability

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            // Animate only while the system model is downloading.
            Group {
                if availability == .modelDownloading {
                    ThinkingMatrix(size: 20, tint: availability.tint)
                } else {
                    Image(systemName: availability.symbol)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(availability.tint)
                }
            }
            .frame(width: 26)
            VStack(alignment: .leading, spacing: 4) {
                Text(availability.title)
                    .font(.appBodyMedium)
                    .foregroundStyle(Palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(availability.detail)
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .appCard()
        .accessibilityElement(children: .combine)
    }
}
