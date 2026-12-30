//
//  OnboardingView.swift
//  LCVI DECA Study App
//
//  A welcome, then six short steps: one question to try, the exam, the event,
//  the date, the daily goal with its reminder, and how Glass looks and feels.
//  Skip applies the defaults.
//

import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.glassReduceMotion) private var reduceMotion

    // MARK: Steps

    private enum Act: Int, CaseIterable {
        case welcome, tryIt, cluster, event, date, goal, look

        /// The progress bar covers the steps, not the welcome.
        static let count = Act.allCases.count - 1
    }

    @State private var act: Act = .welcome
    /// +1 moves forward and -1 moves back, which sets the transition direction.
    @State private var direction: CGFloat = 1

    // MARK: Answers

    @State private var pickedChoice: Int?
    @State private var track: StudyTrack = .cluster(.marketing)
    @State private var eventCode = ""
    @State private var competitionDate: Date?
    @State private var stage = CompetitionStage.likely()
    @State private var goal = 10
    @State private var quickThinkGoal = 1
    @State private var wantsReminders = false
    @State private var reminderHour = 18
    @State private var reminderMinute = 30
    @State private var permissionRequested = false
    @State private var permissionGranted = false
    /// Starts at `.system`, which is what `UserSettings` gives a fresh
    /// install, so the picker and the screen agree from the first frame.
    @State private var appearance: AppearanceMode = .system

    @State private var showQuizPrompt = false
    @State private var showingQuiz = false

    var body: some View {
        ZStack {
            if act == .welcome {
                welcome.transition(.opacity)
            } else {
                VStack(spacing: 0) {
                    StepBar(step: act.rawValue, total: Act.count,
                            label: "Step \(act.rawValue) of \(Act.count)",
                            onBack: act == .tryIt ? nil : { go(to: Act(rawValue: act.rawValue - 1) ?? .tryIt) },
                            exit: "Skip",
                            exitHint: "Starts Glass with the default setup. You can change it later in Settings.") {
                        finish()
                    }
                    ZStack {
                        stepContent
                            .id(act)
                            .transition(stepTransition)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .background(Palette.canvas.ignoresSafeArea())
                .transition(.opacity)
            }
        }
        .statusInk(overBlue: true)
        .clusterQuizPrompt(isPresented: $showQuizPrompt) { showingQuiz = true }
        .fullScreenCover(isPresented: $showingQuiz) {
            ClusterQuizView(flow: .combined) { cluster, event in
                let result = ClusterQuiz.outcome(cluster: cluster, event: event,
                                                 currentEventCode: eventCode)
                withAnimation(reduceMotion ? nil : Motion.gentle) { track = result.track }
                eventCode = result.eventCode
                // Straight on to the event step, which shows the event the
                // quiz chose or offers the picked cluster's events.
                go(to: .event)
            }
        }
    }

    private var stepTransition: AnyTransition {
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
    private var stepContent: some View {
        switch act {
        case .welcome: EmptyView()
        case .tryIt:   tryItStep
        case .cluster: clusterStep
        case .event:   eventStep
        case .date:    dateStep
        case .goal:    goalStep
        case .look:    lookStep
        }
    }

    /// A step's page: its heading on the blue, its content on the page, and
    /// the way on at the foot.
    private func page<Hero: View, Content: View, Foot: View>(
        _ title: String, detail: String? = nil,
        @ViewBuilder hero: () -> Hero,
        @ViewBuilder content: () -> Content,
        @ViewBuilder foot: @escaping () -> Foot
    ) -> some View {
        ScrollView {
            VStack(spacing: Metrics.tileGap) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(title)
                        .font(.appLargeTitle)
                        .tracking(-1)
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if let detail {
                        Text(detail)
                            .font(.appCallout)
                            .lineSpacing(2)
                            .foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    hero()
                }
                .stepBlue()

                VStack(spacing: Metrics.tileGap) { content() }
                    .padding(.horizontal, Metrics.tileGap)
            }
            .padding(.bottom, 20)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { FootBar(content: foot) }
    }

    // MARK: - Welcome

    private var welcome: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    GlassWordmark()
                        .padding(.horizontal, 24)
                        .padding(.top, 14)
                        .accessibilityAddTraits(.isHeader)

                    Spacer(minLength: 14)

                    Deck(behind: [], edges: 4, action: { go(to: .tryIt) }) {
                        VStack(alignment: .leading, spacing: 18) {
                            BlueChip(text: "Marketing", ink: Palette.textPrimary, fill: Palette.cardSunken)
                            Text(Self.demoQuestion)
                                .font(.appStem)
                                .lineSpacing(3)
                                .foregroundStyle(Palette.textPrimary)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .accessibilityHint("Starts setting up Glass")

                    Spacer(minLength: 18)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("A few questions a day until you compete")
                            .font(.appLargeTitle)
                            .tracking(-1.2)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("Works offline, with no account.")
                            .font(.appBody)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 24)

                    WhiteButton(title: "Start") { go(to: .tryIt) }
                        .padding(.horizontal, 16)
                        .padding(.top, 20)

                    Text(PrivacyPolicy.nonAffiliation)
                        .font(.appCaption)
                        .foregroundStyle(Palette.heroQuiet)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                }
                .frame(minHeight: geo.size.height)
            }
        }
        .background(HeroBackground(fullPage: true).ignoresSafeArea())
    }

    // MARK: - 1 · Try one

    // Keep this sample independent of the database so onboarding always works.
    private static let demoQuestion = "A sportswear brand divides its market into groups aged 13–18, 19–34, and 35+. Which segmentation base is being used?"
    private static let demoChoices = ["Psychographic", "Geographic", "Demographic", "Behavioural"]
    private static let demoCorrect = 2
    private static let demoExplanation = "Age is a demographic variable, like income or education. Lifestyle and values would make it psychographic."

    /// Lets the student answer a sample question before setup begins.
    private var tryItStep: some View {
        page("Try one") {
            EmptyView()
        } content: {
            StemCard {
                VStack(alignment: .leading, spacing: 14) {
                    BlueChip(text: "Sample question", ink: Palette.textPrimary, fill: Palette.cardSunken)
                    Text(Self.demoQuestion)
                        .font(.appStem)
                        .lineSpacing(4)
                        .foregroundStyle(Palette.textPrimary)
                }
            }
            .padding(.top, 6)

            ForEach(Self.demoChoices.indices, id: \.self) { index in
                AnswerChoiceButton(letter: ["A", "B", "C", "D"][index],
                                   text: Self.demoChoices[index],
                                   state: demoState(index),
                                   isLocked: pickedChoice != nil) {
                    guard pickedChoice == nil else { return }
                    withAnimation(reduceMotion ? nil : Motion.gentle) { pickedChoice = index }
                    if index == Self.demoCorrect {
                        Haptics.success()
                        SoundEffects.correct()
                    } else {
                        Haptics.error()
                        SoundEffects.wrong()
                    }
                }
            }

            if let pickedChoice {
                VStack(alignment: .leading, spacing: 10) {
                    Text(pickedChoice == Self.demoCorrect ? "Correct" : "The answer is Demographic")
                        .font(.appSectionTitle)
                        .foregroundStyle(pickedChoice == Self.demoCorrect ? Palette.successInk : Palette.dangerInk)
                    Text(Self.demoExplanation)
                        .font(.appBody)
                        .foregroundStyle(Palette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    // No coin figure: this sample is not recorded, so it pays
                    // nothing. "Practice", because an exam pays nothing per
                    // answer (§6a).
                    Text("Glass brings back the ones you miss, and practice answers earn coins for themes and icons.")
                        .font(.appCallout)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .appCard(padding: 20)
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .bottom)))
            }
        } foot: {
            PrimaryButton(title: pickedChoice == nil ? "Set up Glass" : "Next") { go(to: .cluster) }
        }
    }

    private func demoState(_ index: Int) -> AnswerChoiceState {
        guard let pickedChoice else { return .neutral }
        if index == Self.demoCorrect { return .correct }
        return index == pickedChoice ? .wrong : .dimmed
    }

    // MARK: - 2 · Exam

    private var clusterStep: some View {
        page("What are you competing in?",
             detail: "Pick the exam for your event. You can change it later in Settings.") {
            EmptyView()
        } content: {
            ForEach(StudyTrack.allTracks + [.undecided]) { trackRow($0) }
        } foot: {
            PrimaryButton(title: "Next") { go(to: .event) }
        }
    }

    private func trackRow(_ item: StudyTrack) -> some View {
        ChoiceRow(title: item.pickerTitle, symbol: item.symbol, selected: track == item) {
            Haptics.select()
            withAnimation(reduceMotion ? nil : Motion.quick) { track = item }
            if item == .undecided {
                // An event belongs to a cluster, so it cannot outlive this answer.
                eventCode = ""
                showQuizPrompt = true
            } else if let held = DECAEvents.event(forCode: eventCode), !held.belongs(to: item) {
                // Coming back from the event step to pick another exam: the
                // event chosen there must not reach `finish()` beside it.
                eventCode = ""
            }
        }
        .accessibilityHint(item == .undecided ? "Offers a short quiz to find your cluster" : "")
    }

    // MARK: - 3 · Event

    /// Uses the event format to show the relevant practice tools and note any
    /// difference between regional and provincial competition.
    private var eventStep: some View {
        page("Which event?",
             detail: "Glass shows the practice your event is scored on.") {
            EmptyView()
        } content: {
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
            .padding(.top, 8)
        } foot: {
            PrimaryButton(title: eventCode.isEmpty ? "Decide later" : "Next") { go(to: .date) }
        }
    }

    // MARK: - 4 · Date

    private var daysToGo: Int? {
        guard let competitionDate else { return nil }
        let calendar = Calendar.current
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: Date()),
                                       to: calendar.startOfDay(for: competitionDate)).day
    }

    private var dateStep: some View {
        page("When do you compete?",
             detail: competitionDate == nil
                ? "Your chapter advisor has the date. Today counts down to it."
                : "If your exam is on another day, tap this date on Today to add it.") {
            VStack(alignment: .leading, spacing: 14) {
                if let daysToGo {
                    TwoTone.hero("\(daysToGo)", daysToGo == 1 ? "day to go" : "days to go", size: 64, rolls: true)
                }
                HeroChoice(title: "Round", selection: $stage, options: CompetitionStage.allCases) { $0.title }
                    // Three long words need the room.
                    .padding(.horizontal, -8)
            }
        } content: {
            MonthPicker(date: $competitionDate)
                .appCard()
        } foot: {
            VStack(spacing: 2) {
                PrimaryButton(title: "Next", isEnabled: competitionDate != nil) { go(to: .goal) }
                Button {
                    Haptics.tap()
                    competitionDate = nil
                    go(to: .goal)
                } label: {
                    Text("I don't know yet")
                        .font(.appBodyMedium)
                        .foregroundStyle(Palette.textPrimary)
                        .frame(maxWidth: .infinity)
                        .hitTarget()
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 5 · Goal

    private static let goals = [5, 10, 20, 30]

    private var goalStep: some View {
        page("How many questions a day?") {
            VStack(alignment: .leading, spacing: 18) {
                CountingFigure(value: Double(goal), unit: "a day", size: 96)
                    .animation(reduceMotion ? nil : Motion.gentle, value: goal)
                HeroChoice(title: "Questions a day", selection: $goal, options: Self.goals) { "\($0)" }
                if let daysToGo, daysToGo > 0 {
                    Text("\((goal * daysToGo).formatted()) questions before \(stage.name)")
                        .font(.appCallout)
                        .foregroundStyle(.white)
                }
            }
            .padding(.top, -6)
        } content: {
            // Offer this goal only when the selected event includes a roleplay.
            if DECAEvents.event(forCode: eventCode)?.hasAnyRoleplay ?? true {
                PageSection {
                    AppStepper(value: $quickThinkGoal, in: 1...4) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Quick Thinks a day")
                                .font(.appBodyMedium)
                                .foregroundStyle(Palette.textPrimary)
                            // Matches QuickThinkView's two-minute clock.
                            Text("A two-minute practice for your roleplay")
                                .font(.appFootnote)
                                .foregroundStyle(Palette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.vertical, 14)
                }
            }
            reminder
        } foot: {
            PrimaryButton(title: "Next") { go(to: .look) }
        }
    }

    private var reminder: some View {
        PageSection {
            Toggle(isOn: $wantsReminders) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Remind me")
                        .font(.appBodyMedium)
                        .foregroundStyle(Palette.textPrimary)
                    Text(permissionRequested && !permissionGranted
                         ? "Notifications are turned off in iOS Settings."
                         : "Only on days you haven't met your goal")
                        .font(.appFootnote)
                        .foregroundStyle(permissionRequested && !permissionGranted
                                         ? Palette.dangerInk : Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, 14)
            .onChange(of: wantsReminders) { newValue in
                guard newValue else { return }
                Task {
                    permissionGranted = await store.notifications.requestAuthorization()
                    permissionRequested = true
                    if !permissionGranted { wantsReminders = false }
                }
            }

            if wantsReminders {
                RowLine()
                AppTimePicker(hour: $reminderHour, minute: $reminderMinute)
                    .padding(.vertical, 14)
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : Motion.snappy, value: wantsReminders)
    }

    // MARK: - 6 · Look and feel

    /// Every control here writes straight through, so the screen previews it.
    private var lookStep: some View {
        page("Make it yours", detail: "All of this is in Settings too.") {
            EmptyView()
        } content: {
            choice("Appearance", detail: "System matches your iPhone. More colours are in the Shop.") {
                AppSegmentedPicker("Appearance", selection: $appearance,
                                   options: AppearanceMode.allCases) { $0.title }
            }
            .onChange(of: appearance) { store.settings.appearance = $0 }

            choice("Text size", detail: "The smallest size Glass will use. A larger size set in iOS still wins.") {
                AppSegmentedPicker("Text size",
                                   selection: Binding(get: { store.settings.appTextSize },
                                                      set: { store.settings.appTextSize = $0 }),
                                   options: AppTextSize.allCases) { $0.title }
            }

            // Plays a correct answer at the new strength so choosing is
            // feeling. The delay keeps it apart from the picker's own tick.
            choice("Haptics", detail: "How strong vibrations feel. Pick one to feel it.") {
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

            PageSection(title: "Easier to use") {
                toggle("Reduce motion", "Uses fades instead of sliding transitions.",
                       Binding(get: { store.settings.prefersReducedMotion },
                               set: { store.settings.prefersReducedMotion = $0 }))
                RowLine()
                toggle("Mark the exam grid with symbols", "Adds a flag or a checkmark to questions in the cluster exam's grid.",
                       Binding(get: { store.settings.prefersSymbolMarks },
                               set: { store.settings.prefersSymbolMarks = $0 }))
                RowLine()
                toggle("Bigger tap targets", "Makes controls easier to tap without changing their layout.",
                       Binding(get: { store.settings.prefersLargerTapTargets },
                               set: { store.settings.prefersLargerTapTargets = $0 }))
            }

            AIStatusCard(availability: store.ai.availability)

            // Only where Apple's model cannot run. A phone that can, with
            // Apple Intelligence off or still downloading, is not asked to
            // fetch 800 MB it does not need.
            if LocalModelService.isOffered, store.ai.availability == .deviceNotSupported {
                LocalAICoachCard(service: store.localModel, ai: store.ai)
                    .appCard()
            }

            FeatureRow(symbol: "lock.shield",
                       title: "No account. No tracking.",
                       detail: "Every answer and statistic stays on this phone. Only the optional AI coach download uses the internet.")
                .appCard()
        } foot: {
            PrimaryButton(title: "Start studying") {
                Haptics.success()
                finish()
            }
        }
    }

    private func choice<Control: View>(_ title: String, detail: String,
                                       @ViewBuilder control: () -> Control) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.appBodyMedium)
                .foregroundStyle(Palette.textPrimary)
            Text(detail)
                .font(.appFootnote)
                .foregroundStyle(Palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            control().padding(.top, 8)
        }
        .appCard()
    }

    private func toggle(_ title: String, _ detail: String, _ isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.appBodyMedium)
                    .foregroundStyle(Palette.textPrimary)
                Text(detail)
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 13)
    }

    // MARK: - Completion

    private func finish() {
        store.settings.track = track
        store.settings.eventCode = eventCode
        store.settings.quickThinkGoal = quickThinkGoal
        store.settings.dailyGoal = goal
        store.settings.competitionDate = competitionDate
        if competitionDate != nil { store.settings.competitionStage = stage }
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
        // Open the guide after Today finishes its entrance animation.
        if !store.settings.hasSeenGuide {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                store.showGuide = true
            }
        }
    }
}

// MARK: - Pieces shared with Settings

struct FeatureRow: View {
    let symbol: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            IconWell(symbol: symbol)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.appBodyMedium)
                    .foregroundStyle(Palette.textPrimary)
                Text(detail)
                    .font(.appFootnote)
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
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(availability.tint)
                }
            }
            .frame(width: 40, height: 40)
            .background(Circle().fill(Palette.cardSunken.opacity(0.7)))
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
