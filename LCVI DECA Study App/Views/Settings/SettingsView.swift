//
//  SettingsView.swift
//  LCVI DECA Study App
//
//  Settings: the daily goal on one card, and a row for everything else showing
//  how it is set. The pages behind the rows are in SettingsPages.swift.
//

import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore

    enum Page {
        case cluster, event
        case reminders, feedback, appearance, accessibility, ai
        case questionBank, backups, recovery, about, startOver
    }

    /// The page last opened. Kept apart from `pushed` so the screen still has
    /// its contents while it slides away.
    @State private var page: Page = .cluster
    @State private var pushed = false
    /// Copies, because neither service's changes reach a view through the store.
    @State private var aiAvailability: AIAvailability = .deviceNotSupported
    @State private var notificationState: NotificationAuthState = .notDetermined

    private var settings: UserSettings { store.settings }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    HStack {
                        BrandLetter()
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: 44)
                    .padding(.horizontal, 8)
                    .appearIn(0)

                    ScreenHeader("Settings")
                        .padding(.horizontal, 8)
                        .padding(.top, 22)
                        .padding(.bottom, 14)
                        .appearIn(1)

                    goalCard
                        .padding(.bottom, 4)
                        .appearIn(2)
                    PlainList(rows: studyRows)
                        .padding(.bottom, 4)
                        .appearIn(3)
                    PlainList(rows: phoneRows)
                        .padding(.bottom, 4)
                        .appearIn(4)
                    PlainList(rows: dataRows)
                        .appearIn(5)
                }
                .scrollOffsetProbe()
                .padding(.horizontal, 12)
                .padding(.top, 4)
                .padding(.bottom, 24)
            }
            .reportsScrollOffset()
            .appCanvas()
            .rootScreenChrome()
            .navigationDestination(isPresented: $pushed) { destination }
        }
        .onAppear {
            consumeBankIntent()
            store.ai.refreshAvailability()
            Task { await store.notifications.refreshAuthorization() }
        }
        .onReceive(store.ai.$availability) { aiAvailability = $0 }
        .onReceive(store.notifications.$authState) { notificationState = $0 }
        .onChange(of: store.wantsQuestionBank) { _ in consumeBankIntent() }
        // The goal decides whether today still needs a reminder, and the
        // Direct wording names it.
        .onChange(of: settings.dailyGoal) { _ in
            guard settings.remindersEnabled else { return }
            Task { await store.syncNotifications() }
        }
    }

    // MARK: The goal

    private var goalCard: some View {
        AppStepper(value: Binding(get: { settings.dailyGoal },
                                  set: { settings.dailyGoal = $0; store.refresh() }),
                   in: 1...100,
                   ink: Palette.heroInk,
                   plate: .white) {
            VStack(alignment: .leading, spacing: 0) {
                Text("\(settings.dailyGoal)")
                    .font(.appSans(64, weight: .medium))
                    .tracking(-2.5)
                Text(settings.dailyGoal == 1 ? "question a day" : "questions a day")
                    .font(.appCallout)
            }
            .foregroundStyle(.white)
        }
        .cobaltCard()
    }

    // MARK: Rows

    private var studyRows: [PlainRow] {
        var rows = [
            PlainRow(title: "Cluster", value: settings.track.shortName) { open(.cluster) },
            PlainRow(title: "Event", value: settings.event?.code ?? "Not chosen") { open(.event) }
        ]
        // The second daily goal. Hidden for events with no roleplay, like the
        // row on Study.
        if settings.eventHasRoleplay {
            rows.append(PlainRow(title: "Quick Think",
                                 value: "\(settings.quickThinkGoal) a day",
                                 stepper: PlainStepper(value: Binding(get: { settings.quickThinkGoal },
                                                                      set: { settings.quickThinkGoal = $0; store.refresh() }),
                                                       range: 1...10)) {})
        }
        return rows
    }

    private var phoneRows: [PlainRow] {
        [
            PlainRow(title: "Reminders", value: reminderValue) { open(.reminders) },
            PlainRow(title: "Sound and haptics", value: feedbackValue) { open(.feedback) },
            PlainRow(title: "Appearance", value: settings.appearance.title) { open(.appearance) },
            PlainRow(title: "Accessibility",
                     value: settings.hasAccessibilityPreferences ? "Customised" : "Same as iPhone") { open(.accessibility) },
            PlainRow(title: "AI coaching",
                     value: !aiAvailability.isUsable ? "Unavailable" : settings.aiEnabled ? "On" : "Off") { open(.ai) }
        ]
    }

    private var dataRows: [PlainRow] {
        var rows = [
            PlainRow(title: "Question bank",
                     value: store.dashboard.questionBankCount.formatted()) { open(.questionBank) },
            PlainRow(title: "Backups", value: "") { open(.backups) }
        ]
        if store.persistence.recoveryInfo != nil {
            rows.append(PlainRow(title: "Recovery files", value: "Kept") { open(.recovery) })
        }
        rows.append(PlainRow(title: "Help and about", value: "") { open(.about) })
        rows.append(PlainRow(title: "Start over", value: "") { open(.startOver) })
        return rows
    }

    private var reminderValue: String {
        guard settings.remindersEnabled else { return "Off" }
        guard notificationState != .denied else { return "Blocked by iOS" }
        return settings.reminderDate.formatted(date: .omitted, time: .shortened)
    }

    private var feedbackValue: String {
        switch (settings.soundEnabled, settings.hapticsEnabled) {
        case (true, true):   return "On"
        case (true, false):  return "Sound only"
        case (false, true):  return "Haptics only"
        case (false, false): return "Off"
        }
    }

    // MARK: Opening a page

    private func open(_ page: Page) {
        self.page = page
        pushed = true
    }

    @ViewBuilder
    private var destination: some View {
        switch page {
        case .cluster:       ClusterSettingsView()
        case .event:         EventSettingsView()
        case .reminders:     ReminderSettingsView()
        case .feedback:      FeedbackSettingsView()
        case .appearance:    AppearanceSettingsView()
        case .accessibility: AccessibilityView()
        case .ai:            AISettingsView(ai: store.ai)
        case .questionBank:  QuestionBankManagerView()
        case .backups:       BackupSettingsView()
        case .recovery:      RecoverySettingsView()
        case .about:         AboutSettingsView()
        case .startOver:     StartOverView()
        }
    }

    private func consumeBankIntent() {
        guard store.wantsQuestionBank else { return }
        store.wantsQuestionBank = false
        // Next runloop: the push animates instead of appearing pre-committed.
        DispatchQueue.main.async { open(.questionBank) }
    }
}

// MARK: - Event settings

/// The event picker on a screen of its own. It is a search field with a
/// suggestion list, which made it the tallest thing on the Settings page and
/// pushed everything below it out of reach.
struct EventSettingsView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showingQuiz = false

    private var settings: UserSettings { store.settings }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                QuizEntryCard(title: "Find your event",
                                detail: "Answer a few questions to see which events fit you.") {
                    showingQuiz = true
                }

                Text("Or choose an event by code or name.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                // Editable here because students commit to an event weeks
                // after they start studying, and the catalogue may be
                // corrected between seasons, so the stored code is
                // re-resolved every time it is read.
                EventPicker(eventCode: Binding(get: { settings.eventCode },
                                               set: { settings.eventCode = $0; store.refresh() }),
                            cluster: settings.selectionCluster,
                            onSelectEvent: { event in
                    settings.track = event.recommendedStudyTrack
                    store.refresh()
                }) { newCluster in
                    settings.track = .cluster(newCluster)
                    store.refresh()
                }
                .appCard()
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.vertical, 14)
        }
        .appCanvas()
        .navigationTitle("Competitive event")
        .toolbar(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $showingQuiz) {
            ClusterQuizView(flow: .eventOnly(currentCluster: settings.selectionCluster)) { cluster, event in
                store.applyEventQuiz(cluster: cluster, event: event)
            }
        }
    }
}

// MARK: - Cluster settings

struct ClusterSettingsView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var selection: StudyTrack = .cluster(.marketing)
    @State private var showQuizPrompt = false
    @State private var showingQuiz = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("This sets what daily practice, cluster exams, roleplays, Quick Think, indicator tracking and Exam Cram draw on. Your progress is kept either way.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                QuizEntryCard(title: "Take the cluster quiz",
                                detail: "8 short questions show your top 3 clusters.") {
                    showingQuiz = true
                }

                TrackPicker(selection: $selection, includesUndecided: true)
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.vertical, 14)
        }
        .appCanvas()
        .navigationTitle("Cluster")
        .toolbar(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { selection = store.settings.track }
        // Only a change the student made is written. The guard also covers
        // `onAppear` loading the stored value and a finished quiz syncing
        // `selection` back, neither of which should re-open the prompt.
        .onChange(of: selection) { newValue in
            guard newValue != store.settings.track else { return }
            if newValue == .undecided {
                store.markClusterUndecided()
                showQuizPrompt = true
            } else {
                store.settings.track = newValue
                // An event from another cluster would keep naming itself on
                // Study and deciding whether roleplays show.
                if let held = store.settings.event, !held.belongs(to: newValue) {
                    store.settings.eventCode = ""
                }
                store.refresh()
            }
        }
        .clusterQuizPrompt(isPresented: $showQuizPrompt) { showingQuiz = true }
        .fullScreenCover(isPresented: $showingQuiz) {
            ClusterQuizView(flow: .clusterOnly) { cluster, event in
                store.applyClusterQuiz(cluster: cluster, event: event)
                selection = store.settings.track
            }
        }
    }
}

// MARK: - Open-source licences

/// The notices Glass's open-source parts ask to ship with it. MIT's one
/// condition is that its notice travels with every copy, and the llama
/// runtime is inside the app bundle, so a link to the project would not meet
/// it. The font licences are read from the OFL files that already ship beside
/// the fonts, so this screen cannot drift from them.
struct LicencesView: View {
    private struct Entry: Identifiable {
        let name: String
        let use: String
        let text: String
        var id: String { name }
    }

    /// Copyright lines as each project's own LICENSE file states them:
    /// llama.cpp at build b10199, which the pinned llama.swift 2.10199.0 wraps.
    private static let code: [Entry] = [
        Entry(name: "llama.cpp", use: "Runs the optional AI coach on this phone. MIT License.",
              text: mit("Copyright (c) 2023-2026 The ggml authors")),
        Entry(name: "llama.swift", use: "Connects the AI coach to llama.cpp. MIT License.",
              text: mit("Copyright 2025 Mattt (https://mat.tt)")),
    ]

    private static let fonts: [Entry] = [
        font("Instrument Serif", use: "The wordmark in the Serif intro.", file: "OFL-InstrumentSerif"),
        font("Manrope", use: "All text in the app.", file: "OFL-Manrope"),
        font("Michroma", use: "The Glass wordmark at the top of Study and Progress, and in the Etched intro.", file: "OFL-Michroma"),
        font("Sacramento", use: "The wordmark in the Script intro.", file: "OFL-Sacramento"),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.sectionSpacing) {
                Text("Glass is built with the open-source code and fonts below. Their licences ask for these notices to ship with the app.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                group("Code", Self.code)
                group("Fonts", Self.fonts)

                VStack(alignment: .leading, spacing: Metrics.headerGap) {
                    SectionHeader(title: "AI model")
                    card(Entry(name: LocalModelCatalog.displayName,
                               use: "Downloaded only if you add the AI coach.",
                               text: "\(LocalModelCatalog.attribution). \(LocalModelCatalog.licenceNote) The licence is at llama.com/llama3_2/license and the acceptable use policy at llama.com/llama3_2/use-policy."))
                }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.vertical, 14)
        }
        .appCanvas()
        .navigationTitle("Licences")
        .toolbar(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func group(_ title: String, _ entries: [Entry]) -> some View {
        VStack(alignment: .leading, spacing: Metrics.headerGap) {
            SectionHeader(title: title)
            VStack(alignment: .leading, spacing: Metrics.stackSpacing) {
                ForEach(entries) { card($0) }
            }
        }
    }

    private func card(_ entry: Entry) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            CardHeading(title: entry.name, caption: entry.use)
            Text(entry.text)
                .font(.appCaption)
                .foregroundStyle(Palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    private static func mit(_ copyright: String) -> String {
        """
        \(copyright)

        Permission is hereby granted, free of charge, to any person obtaining a copy of \
        this software and associated documentation files (the "Software"), to deal in the \
        Software without restriction, including without limitation the rights to use, \
        copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the \
        Software, and to permit persons to whom the Software is furnished to do so, \
        subject to the following conditions:

        The above copyright notice and this permission notice shall be included in all \
        copies or substantial portions of the Software.

        THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR \
        IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS \
        FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR \
        COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN \
        AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION \
        WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
        """
    }

    private static func font(_ name: String, use: String, file: String) -> Entry {
        let text = Bundle.main.url(forResource: file, withExtension: "txt")
            .flatMap { try? String(contentsOf: $0, encoding: .utf8) }
            .map { reflow($0) }
            ?? "SIL Open Font License, Version 1.1 (openfontlicense.org)."
        return Entry(name: name, use: "\(use) SIL Open Font License.", text: text)
    }

    /// The OFL files are hard-wrapped at 70 characters for a terminal, so on a
    /// phone every line would break twice. Lines are joined back into
    /// paragraphs; headings, lines ending in a colon and paragraph ends keep
    /// their breaks, and the rules of dashes are dropped.
    private static func reflow(_ raw: String) -> String {
        raw.components(separatedBy: "\n\n").compactMap { block -> String? in
            var out = ""
            var hardBreak = true
            for rawLine in block.components(separatedBy: "\n") {
                let line = rawLine.trimmingCharacters(in: .whitespaces)
                if line.isEmpty || line.allSatisfy({ $0 == "-" }) {
                    hardBreak = true
                    continue
                }
                if !out.isEmpty { out += hardBreak ? "\n" : " " }
                out += line
                let isHeading = line.count <= 40 && line == line.uppercased()
                    && line.contains(where: \.isLetter)
                hardBreak = isHeading || line.hasSuffix(":")
            }
            return out.isEmpty ? nil : out
        }
        .joined(separator: "\n\n")
    }
}

// MARK: - AI status detail

struct AIStatusView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.sectionSpacing) {
                AIStatusCard(availability: store.ai.availability)

                VStack(alignment: .leading, spacing: 11) {
                    SectionHeader(title: "What AI coaching does")
                    VStack(alignment: .leading, spacing: 12) {
                        FeatureRow(symbol: "text.bubble",
                                   title: "Explains wrong answers",
                                   detail: "Explains why your choice was incorrect and why the stored answer fits the question.")
                        FeatureRow(symbol: "lightbulb",
                                   title: "Study advice",
                                   detail: "A short plan based on your weakest indicators and topics.")
                        FeatureRow(symbol: "person.wave.2",
                                   title: "Roleplay coaching",
                                   detail: "Reviews your response against the rubric and suggests a stronger answer.")
                        FeatureRow(symbol: "bolt",
                                   title: "Quick Think feedback",
                                   detail: "Identifies what worked, what needs revision and how to phrase it clearly.")
                    }
                    .appCard()
                }

                VStack(alignment: .leading, spacing: 11) {
                    SectionHeader(title: "What AI never does")
                    VStack(alignment: .leading, spacing: 10) {
                        ruleRow("It never decides the correct answer.",
                                "Correct answers always come from your local question bank. The model is told the answer as fact and only explains it.")
                        Divider().overlay(Palette.stroke)
                        ruleRow("It never sends your work anywhere.",
                                "Coaching runs on this phone. Glass only uses the internet if you choose to download the optional local AI coach, over Wi-Fi.")
                        Divider().overlay(Palette.stroke)
                        ruleRow("It never blocks the app.",
                                "If the model is unavailable or fails, you get the written explanation or the manual rubric instead.")
                    }
                    .appCard()
                }

                VStack(alignment: .leading, spacing: 11) {
                    SectionHeader(title: "Status details")
                    VStack(spacing: 12) {
                        detailRow("Foundation Models framework",
                                  frameworkAvailable ? "Available on this OS" : "Not available on this OS version")
                        Divider().overlay(Palette.stroke)
                        detailRow("Apple Intelligence",
                                  appleIntelligenceLine)
                        Divider().overlay(Palette.stroke)
                        detailRow("Local model", modelLine)
                        Divider().overlay(Palette.stroke)
                        detailRow("Coaching in this app",
                                  store.ai.isUsable ? "Enabled" : "Using offline fallbacks")
                    }
                    .appCard()

                    Button {
                        Haptics.tap()
                        store.ai.refreshAvailability()
                    } label: {
                        Label("Check again", systemImage: "arrow.clockwise")
                            .font(.appFootnote.weight(.semibold))
                            .foregroundStyle(Palette.accent)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.vertical, 14)
        }
        .appCanvas()
        .navigationTitle("AI feedback")
        .toolbar(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { store.ai.refreshAvailability() }
    }

    private var frameworkAvailable: Bool {
        if #available(iOS 26.0, *) { return true }
        return false
    }

    private var appleIntelligenceLine: String {
        switch store.ai.availability {
        case .available:                   return "On"
        case .appleIntelligenceNotEnabled: return "Off. Enable it in iOS Settings"
        case .deviceNotSupported:          return "Not supported on this device"
        case .modelDownloading:            return "On"
        case .temporarilyUnavailable:      return "Unknown"
        // This row is about Apple's model specifically, which is exactly what
        // is missing when the local coach is the one running.
        case .localCoachAvailable:         return "Not supported on this device"
        }
    }

    private var modelLine: String {
        switch store.ai.availability {
        case .available:                   return "Ready"
        case .modelDownloading:            return "Downloading"
        case .deviceNotSupported:          return "Unavailable"
        case .appleIntelligenceNotEnabled: return "Not loaded"
        case .temporarilyUnavailable:      return "Unavailable right now"
        case .localCoachAvailable:         return "Local coach ready"
        }
    }

    private func ruleRow(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Label(title, systemImage: "checkmark.shield.fill")
                .font(.appCallout.weight(.medium))
                .foregroundStyle(Palette.textPrimary)
            Text(body)
                .font(.appCaption)
                .foregroundStyle(Palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func detailRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(title)
                .font(.appFootnote)
                .foregroundStyle(Palette.textSecondary)
            Spacer(minLength: 8)
            Text(value)
                .font(.appFootnote.weight(.medium))
                .foregroundStyle(Palette.textPrimary)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Share sheet

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
