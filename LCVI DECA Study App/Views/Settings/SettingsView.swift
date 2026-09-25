//
//  SettingsView.swift
//  LCVI DECA Study App
//

import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.glassReduceMotion) private var reduceMotion

    @State private var showingResetConfirm = false
    @State private var showingResetEverythingConfirm = false
    @State private var exportURL: URL?
    @State private var showingShare = false
    @State private var showingImporter = false
    @State private var importMessage: String?
    @State private var showingImportAlert = false
    /// A decoded backup waiting on the student's go-ahead.
    @State private var pendingRestore: ExportBundle?
    @State private var restoreTitle = ""
    @State private var showingRestoreConfirm = false
    @State private var notificationDenied = false
    /// Local state triggers navigation reliably on iOS 16 after the view mounts.
    @State private var pushQuestionBank = false

    private var settings: UserSettings { store.settings }

    /// "Script is locked. Unlock it in the Shop." with however many intros
    /// are still locked, so a new one needs no change here.
    private var lockedIntrosLine: String {
        let locked = IntroStyle.allCases.filter { !settings.ownsIntro($0) }.map(\.title)
        let names = locked.count > 1
            ? locked.dropLast().joined(separator: ", ") + " and " + (locked.last ?? "")
            : (locked.first ?? "")
        return locked.count > 1 ? "\(names) are locked. Unlock them in the Shop."
                                : "\(names) is locked. Unlock it in the Shop."
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: Metrics.sectionSpacing) {
                        VStack(spacing: 14) {
                            VStack(spacing: 8) {
                                CenteredHeader("Settings")
                                Text("No account or tracking. Your study data stays on this phone.")
                                    .font(.appCallout)
                                    .foregroundStyle(Palette.textSecondary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)

                            jumpBar(proxy)
                        }
                        .appearIn(0)

                        studySection.appearIn(0)
                        reminderSection.appearIn(1)
                        feedbackSection.appearIn(2)
                        appearanceSection.appearIn(3)
                        aiSection.appearIn(4)
                        dataSection.appearIn(5)
                        aboutSection.appearIn(6)
                        resetSection.appearIn(7)
                    }
                    .scrollOffsetProbe()
                    .padding(.horizontal, Metrics.gutter)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                }
            }
            .reportsScrollOffset()
            .appCanvas()
            .rootScreenChrome()
            .navigationDestination(isPresented: $pushQuestionBank) {
                QuestionBankManagerView()
            }
        }
        .onAppear {
            consumeBankIntent()
            store.ai.refreshAvailability()
            Task { await store.notifications.refreshAuthorization() }
        }
        .onChange(of: store.wantsQuestionBank) { _ in consumeBankIntent() }
        .sheet(isPresented: $showingShare) {
            if let exportURL {
                ShareSheet(items: [exportURL])
            }
        }
        .fileImporter(isPresented: $showingImporter,
                      allowedContentTypes: [.json],
                      allowsMultipleSelection: false) { result in
            handleRestore(result)
        }
        .alert("Restore", isPresented: $showingImportAlert) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(importMessage ?? "")
        }
        .confirmationDialog(restoreTitle,
                            isPresented: $showingRestoreConfirm,
                            titleVisibility: .visible,
                            presenting: pendingRestore) { bundle in
            if bundle.progress == nil {
                Button("Add questions") { applyRestore(bundle) }
            } else {
                Button("Restore", role: .destructive) { applyRestore(bundle) }
            }
            Button("Cancel", role: .cancel) { pendingRestore = nil }
        } message: { bundle in
            Text(restoreWarning(for: bundle))
        }
        .confirmationDialog("Reset progress?",
                            isPresented: $showingResetConfirm,
                            titleVisibility: .visible) {
            Button("Reset progress", role: .destructive) {
                store.resetProgress(keepQuestionBank: true)
                Haptics.warning()
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This clears your study history: your streak and calendar, review schedule, mistake notebook, indicator scores, cluster exams, practice history, roleplays, Quick Think answers and badges. Your questions and bookmarks are kept, and so are your coins and Shop purchases.")
        }
        .confirmationDialog("Erase everything?",
                            isPresented: $showingResetEverythingConfirm,
                            titleVisibility: .visible) {
            Button("Erase everything", role: .destructive) {
                store.eraseEverything()
                Haptics.warning()
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text(eraseEverythingWarning)
        }
    }

    /// Includes the model only when it is installed, because restoring it
    /// requires another download, and the recovery files only when there are
    /// some.
    private var eraseEverythingWarning: String {
        var text = "This deletes your progress, every question you've added, "
                 + "your coins and your Shop purchases. "
                 + "The bundled sample content will be restored. "
                 // Accessibility survives on purpose: a student who needs
                 // large text should not lose it to an erase.
                 + "Your settings go back to their defaults, apart from Accessibility, and setup starts again."
        if store.persistence.recoveryInfo != nil {
            text += " The preserved recovery files are deleted too."
        }
        if LocalModelService.isModelPresent {
            text += " The \(LocalModelCatalog.approximateMegabytes) MB AI model is deleted too "
                  + "and would need downloading again."
        }
        return text + " This cannot be undone."
    }

    // MARK: Jump bar

    /// The groups the jump bar can scroll to. Reset is deliberately not one:
    /// it sits last on the page and should be reached on purpose.
    private enum SettingsGroup: String, CaseIterable, Identifiable {
        case study, reminders, feedback, appearance, ai, data, about
        var id: String { rawValue }

        var chip: String {
            switch self {
            case .study:      return "Study"
            case .reminders:  return "Reminders"
            case .feedback:   return "Sound"
            case .appearance: return "Appearance"
            case .ai:         return "AI"
            case .data:       return "Data"
            case .about:      return "About"
            }
        }
    }

    /// A row of shortcuts to each group, so the page reads as a list of topics
    /// before it reads as a long scroll.
    private func jumpBar(_ proxy: ScrollViewProxy) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(SettingsGroup.allCases) { group in
                    FilterChip(label: group.chip, action: {
                        withAnimation(reduceMotion ? nil : Motion.page) {
                            proxy.scrollTo(group, anchor: .top)
                        }
                    })
                    .accessibilityHint("Scrolls to \(group.chip) settings")
                }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.vertical, 4)
        }
        // Chips run edge to edge and scroll under the gutters.
        .padding(.horizontal, -Metrics.gutter)
    }

    // MARK: Study

    private var studySection: some View {
        settingsSection("Study", id: .study) {
            VStack(spacing: 14) {
                NavigationLink {
                    ClusterSettingsView()
                } label: {
                    navRow(symbol: settings.track.symbol,
                           tint: settings.track.tint,
                           title: "Cluster",
                           value: settings.track.displayName)
                }
                .buttonStyle(.plain)

                rowDivider

                NavigationLink {
                    EventSettingsView()
                } label: {
                    navRow(symbol: "trophy.fill",
                           tint: Palette.emphasis,
                           title: "Competitive event",
                           value: settings.event.map { "\($0.code) · \($0.name)" } ?? "Not chosen yet")
                }
                .buttonStyle(.plain)

                rowDivider

                goalRow(symbol: "target",
                        tint: Palette.accent,
                        title: "Daily questions",
                        value: Binding(get: { settings.dailyGoal },
                                       set: { settings.dailyGoal = $0; store.refresh() }),
                        range: 1...100,
                        unit: { "\($0) question\($0 == 1 ? "" : "s") a day" })

                // The second daily goal. Hidden for events with no roleplay
                // component; the same rule that hides the dial on the home
                // screen.
                if settings.eventHasRoleplay {
                    rowDivider

                    goalRow(symbol: "brain.head.profile",
                            tint: Palette.emphasis,
                            title: "Daily Quick Think",
                            value: Binding(get: { settings.quickThinkGoal },
                                           set: { settings.quickThinkGoal = $0; store.refresh() }),
                            range: 1...10,
                            unit: { "\($0) prompt\($0 == 1 ? "" : "s") a day" })
                }
            }
        }
    }

    /// One goal: the icon and name on the left, the value spoken as a
    /// sentence beneath, the stepper on the right. It used to be a heading
    /// showing the number over a stepper showing the same number again.
    private func goalRow(symbol: String,
                         tint: Color,
                         title: String,
                         value: Binding<Int>,
                         range: ClosedRange<Int>,
                         unit: @escaping (Int) -> String) -> some View {
        AppStepper(value: value, in: range) {
            HStack(spacing: 12) {
                rowIcon(symbol, tint: tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.appCallout)
                        .foregroundStyle(Palette.textPrimary)
                    Text(unit(value.wrappedValue))
                        .font(.appCaption)
                        .foregroundStyle(Palette.textSecondary)
                        .monospacedDigit()
                }
            }
        }
    }

    // MARK: Reminders

    private var reminderSection: some View {
        settingsSection("Reminders", id: .reminders) {
            VStack(spacing: 14) {
                toggleRow(symbol: "bell.fill",
                          tint: Palette.accent,
                          title: "Daily reminder",
                          detail: "A notification at a time you choose. Skipped on days you've already met your goal.",
                          isOn: Binding(get: { settings.remindersEnabled },
                                        set: { newValue in
                                            if newValue {
                                                enableReminders()
                                            } else {
                                                settings.remindersEnabled = false
                                                store.notifications.cancelDailyReminder()
                                            }
                                        }))

                if notificationDenied {
                    InfoBanner(systemImage: "bell.slash",
                               title: "Notifications are off for this app",
                               message: "Turn them on in the iOS Settings app to use reminders.",
                               tint: Palette.emphasis)
                }

                if settings.remindersEnabled {
                    rowDivider

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Time")
                            .font(.appCallout)
                            .foregroundStyle(Palette.textPrimary)
                        AppTimePicker(hour: Binding(get: { settings.reminderHour },
                                                    set: { settings.reminderHour = $0; syncNotifications() }),
                                      minute: Binding(get: { settings.reminderMinute },
                                                      set: { settings.reminderMinute = $0; syncNotifications() }))
                    }

                    rowDivider

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Wording")
                            .font(.appCallout)
                            .foregroundStyle(Palette.textPrimary)
                        AppSegmentedPicker("Reminder wording",
                                           selection: Binding(get: { settings.reminderStyle },
                                                              set: { settings.reminderStyle = $0; syncNotifications() }),
                                           options: ReminderStyle.allCases) { $0.title }
                        Text("Example: \"\(settings.reminderStyle.body(goal: settings.dailyGoal))\"")
                            .font(.appCaption)
                            .foregroundStyle(Palette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .animation(Motion.snappy, value: settings.remindersEnabled)
            // The goal decides whether today still needs a reminder, and the
            // Direct wording names it.
            .onChange(of: settings.dailyGoal) { _ in
                if settings.remindersEnabled { syncNotifications() }
            }
            // Follows iOS rather than only the last request: shown while
            // reminders are on and iOS has Glass's notifications off, kept
            // after a refused request so the switch staying off is explained,
            // and gone once they are allowed.
            .onReceive(store.notifications.$authState) { state in
                notificationDenied = state == .denied && (settings.remindersEnabled || notificationDenied)
            }
        }
    }

    private func enableReminders() {
        Task { @MainActor in
            let granted = await store.notifications.requestAuthorization()
            notificationDenied = !granted
            settings.remindersEnabled = granted
            if granted { await store.syncNotifications() }
        }
    }

    private func syncNotifications() {
        Task { await store.syncNotifications() }
    }

    // MARK: Sound and haptics

    private var feedbackSection: some View {
        settingsSection("Sound and haptics", id: .feedback) {
            VStack(spacing: 14) {
                toggleRow(symbol: "speaker.wave.2.fill",
                          tint: Palette.accent,
                          title: "Answer sounds",
                          detail: "A short tone for right and wrong answers. The silent switch mutes it, and it never stops your music.",
                          isOn: Binding(get: { settings.soundEnabled },
                                        set: { settings.soundEnabled = $0; if $0 { SoundEffects.correct() } }))

                rowDivider

                toggleRow(symbol: "iphone.radiowaves.left.and.right",
                          tint: Palette.accent,
                          title: "Haptics",
                          detail: "Vibrations when you tap and when you answer.",
                          isOn: Binding(get: { settings.hapticsEnabled },
                                        set: { settings.hapticsEnabled = $0; if $0 { Haptics.tap() } }))

                if settings.hapticsEnabled {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Strength")
                            .font(.appCallout)
                            .foregroundStyle(Palette.textPrimary)
                        AppSegmentedPicker("Haptic strength",
                                           selection: Binding(get: { settings.hapticStrength },
                                                              set: {
                                                                  settings.hapticStrength = $0
                                                                  // Play a correct answer at the new
                                                                  // strength, so choosing is feeling.
                                                                  // After the picker's own tick, so
                                                                  // the two do not blur into one.
                                                                  DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                                                                      Haptics.success()
                                                                  }
                                                              }),
                                           options: HapticStrength.allCases) { $0.title }
                    }
                    .padding(.leading, 36)
                }
            }
            .animation(Motion.snappy, value: settings.hapticsEnabled)
        }
    }

    // MARK: Appearance

    private var appearanceSection: some View {
        settingsSection("Appearance", id: .appearance) {
            VStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 12) {
                        rowIcon("circle.lefthalf.filled", tint: Palette.accent)
                        Text("Light or dark")
                            .font(.appCallout)
                            .foregroundStyle(Palette.textPrimary)
                    }
                    AppSegmentedPicker("Light or dark",
                                       selection: Binding(get: { settings.appearance },
                                                          set: { settings.appearance = $0 }),
                                       options: AppearanceMode.allCases) { $0.title }
                }

                rowDivider

                // The subtitle shows whether the student changed an
                // app-specific setting.
                NavigationLink {
                    AccessibilityView()
                } label: {
                    navRow(symbol: "figure.arms.open",
                           tint: Palette.accent,
                           title: "Accessibility",
                           value: settings.hasAccessibilityPreferences
                               ? "Text size and motion. Using your Glass settings."
                               : "Text size and motion. Following your iPhone.")
                }
                .buttonStyle(.plain)

                rowDivider

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 12) {
                        rowIcon("sparkles", tint: Palette.accent)
                        Text("Launch intro")
                            .font(.appCallout)
                            .foregroundStyle(Palette.textPrimary)
                        Spacer(minLength: 8)
                        Button {
                            Haptics.tap()
                            store.showIntro = true
                        } label: {
                            Text("Play")
                                .font(.appFootnote.weight(.semibold))
                                .foregroundStyle(Palette.accent)
                                .hitTarget()
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Play the intro")
                    }
                    // Explain why the locked option cannot be selected.
                    AppSegmentedPicker("Launch intro",
                                       selection: Binding(get: { settings.introStyle },
                                                          set: { settings.introStyle = $0 }),
                                       options: IntroStyle.allCases) { style in
                        settings.ownsIntro(style) ? style.title : "\(style.title) 🔒"
                    }
                    Text(settings.introStyle.detail)
                        .font(.appCaption)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if !settings.ownsEveryIntro {
                        Button {
                            Haptics.tap()
                            store.requestedTab = .shop
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "lock.fill")
                                    .font(.system(size: 11, weight: .bold))
                                Text(lockedIntrosLine)
                                    .font(.appCaption)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 10, weight: .semibold))
                            }
                            .foregroundStyle(Palette.accent)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(PressableButtonStyle(scale: 0.99, haptic: false))
                    }
                }
            }
        }
    }

    // MARK: AI

    private var aiSection: some View {
        settingsSection("AI coaching", id: .ai) {
            VStack(spacing: 14) {
                // The value is one of the five required status strings, word
                // for word. The row names what is behind it rather than
                // repeating the section heading.
                NavigationLink {
                    AIStatusView()
                } label: {
                    navRow(symbol: store.ai.availability.symbol,
                           tint: store.ai.availability.tint,
                           title: "Status and details",
                           value: store.ai.availability.title)
                }
                .buttonStyle(.plain)

                // Offered where Apple's model cannot run at all, and kept on
                // screen whenever a model is on disk or on its way, because
                // this card is the only way to delete it.
                if LocalModelService.isOffered,
                   store.ai.availability == .deviceNotSupported
                    || store.ai.availability == .localCoachAvailable
                    || store.localModel.state != .notDownloaded {
                    rowDivider
                    LocalAICoachCard(service: store.localModel, ai: store.ai, showsIntroCopy: false)
                }

                if store.ai.availability.isUsable {
                    rowDivider

                    toggleRow(symbol: "wand.and.stars",
                              tint: Palette.accent,
                              title: "Use AI coaching",
                              detail: "Feedback on your answers and roleplays, written on this phone.",
                              isOn: Binding(get: { settings.aiEnabled },
                                            set: { settings.aiEnabled = $0; store.ai.userEnabled = $0 }))

                    if settings.aiEnabled {
                        rowDivider
                        toggleRow(symbol: "text.bubble",
                                  tint: Palette.accent,
                                  title: "Explain answers automatically",
                                  detail: "When this is off, tap \"Explain with AI\" when you want help.",
                                  isOn: Binding(get: { settings.aiAutoExplain },
                                                set: { settings.aiAutoExplain = $0 }))
                    }
                }
            }
            .animation(Motion.snappy, value: settings.aiEnabled)
        }
    }

    // MARK: Data

    private var dataSection: some View {
        settingsSection("Questions and backups", id: .data) {
            VStack(spacing: 14) {
                NavigationLink {
                    QuestionBankManagerView()
                } label: {
                    navRow(symbol: "tray.full.fill",
                           tint: Palette.accent,
                           title: "Question bank",
                           value: "\(store.dashboard.questionBankCount.formatted()) questions. Add, import, edit or export them.")
                }
                .buttonStyle(.plain)

                rowDivider

                Button {
                    Haptics.tap()
                    exportBackup()
                } label: {
                    settingsRow(symbol: "square.and.arrow.up",
                                title: "Export backup",
                                subtitle: "Saves your study history and settings as one file, with the questions you added and your bookmarks. Coins and Shop items are not included.",
                                tint: Palette.accent)
                }
                .buttonStyle(.plain)

                rowDivider

                Button {
                    Haptics.tap()
                    showingImporter = true
                } label: {
                    settingsRow(symbol: "square.and.arrow.down",
                                title: "Restore from backup",
                                subtitle: "Replaces your study history and settings with the file's, and adds its questions and bookmarks. Your coins and Shop items stay, and so do your badges.",
                                tint: Palette.accent)
                }
                .buttonStyle(.plain)

                if let recovery = store.persistence.recoveryInfo {
                    rowDivider

                    NavigationLink {
                        DataRecoveryView(info: recovery, onDelete: {
                            store.persistence.discardRecoveryFiles()
                            // Re-publishes, so this row goes with the files.
                            store.refresh()
                        })
                    } label: {
                        navRow(symbol: "externaldrive.badge.exclamationmark",
                               tint: Palette.emphasis,
                               title: "Preserved recovery files",
                               value: "Save the database files Glass kept after a load failure.")
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func exportBackup() {
        let bundle = store.importExport.makeExport(includeProgress: true,
                                                   includeSettings: true,
                                                   includeBundledQuestions: false,
                                                   settings: settings,
                                                   streak: store.streakStore.state)
        guard let url = store.importExport.writeExportFile(bundle) else { return }
        exportURL = url
        showingShare = true
    }

    private func consumeBankIntent() {
        guard store.wantsQuestionBank else { return }
        store.wantsQuestionBank = false
        // Next runloop: the push animates instead of appearing pre-committed.
        DispatchQueue.main.async { pushQuestionBank = true }
    }

    private static let newerBackupMessage =
        "This backup was made by a newer version of Glass. Update Glass to restore it."

    /// Reads and checks the file, then asks before changing anything. It used
    /// to overwrite the student's history the moment a file was picked, and
    /// a month-old backup picked by mistake could not be undone.
    private func handleRestore(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }

            let data: Data
            switch ImportExportService.readPickedFile(url, limit: ImportExportService.backupSizeLimit) {
            case .success(let read):
                data = read
            case .failure(.tooLarge):
                showImportMessage("That file is too large to be a Glass backup.")
                return
            case .failure(.unreadable):
                showImportMessage("That file couldn't be read.")
                return
            }
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            guard let bundle = try? decoder.decode(ExportBundle.self, from: data) else {
                showImportMessage("That isn't a Glass backup file.")
                return
            }
            guard bundle.formatVersion <= ExportBundle.currentFormatVersion else {
                showImportMessage(Self.newerBackupMessage)
                return
            }
            pendingRestore = bundle
            // Held apart from the file, so clearing the file as the dialog
            // closes does not change its title on the way out.
            restoreTitle = bundle.progress == nil ? "Add these questions?" : "Restore this backup?"
            // Once the file picker has finished closing, so the question is
            // not lost behind it.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { showingRestoreConfirm = true }

        case .failure(let error):
            showImportMessage(error.localizedDescription)
        }
    }

    /// Says what this particular file will replace and what it leaves alone.
    private func restoreWarning(for bundle: ExportBundle) -> String {
        let settingsLine = bundle.settings == nil ? "." : ", and your settings are set from the file."
        guard let progress = bundle.progress else {
            return "This file has questions but no study history. Its new questions and bookmarks are added"
                + (bundle.settings == nil ? ", and nothing else on this phone changes." : settingsLine)
        }
        let saved = bundle.exportedAt.formatted(date: .abbreviated, time: .shortened)
        var text = "This backup was saved \(saved). The study history on this phone is replaced with the file's: "
        if progress.practiceSessions != nil {
            text += "your streak and calendar, review schedule, mistake notebook, indicator scores, "
                  + "cluster exams, practice history, roleplays and Quick Think answers."
        } else {
            text += "your streak and calendar, review schedule, mistake notebook, indicator scores "
                  + "and cluster exams. The file is from an older version of Glass, so this phone "
                  + "keeps its own practice history and its roleplay and Quick Think answers."
        }
        text += " Its questions and bookmarks are added" + settingsLine
        return text + " Your coins and Shop items stay, and so do your badges. This can't be undone."
    }

    private func applyRestore(_ bundle: ExportBundle) {
        pendingRestore = nil
        switch store.importExport.restore(bundle, settings: settings, streakStore: store.streakStore) {
        case .success(let summary):
            // A restored streak can end days ago; the missed days are settled
            // now rather than at the next launch.
            store.streaks.reconcile()
            // A 1.0 file stores exam mistakes in the shuffled slots its exams
            // displayed; the upgrade repair has to run over them again.
            if bundle.formatVersion < 2, bundle.progress != nil {
                store.repairExamMistakesIfNeeded(force: true)
            }
            // The AI switch is read into the service rather than observed.
            store.ai.userEnabled = settings.aiEnabled
            store.refresh()
            if summary.restoredSettings && settings.remindersEnabled {
                // The file can turn reminders on for a phone that never
                // allowed them. This asks, or turns the switch back off and
                // shows why.
                enableReminders()
            } else {
                syncNotifications()
            }
            Haptics.success()
            showImportMessage(restoreMessage(for: summary), afterDialog: true)
        case .failure(.newerFormat):
            showImportMessage(Self.newerBackupMessage, afterDialog: true)
        case .failure(.saveFailed):
            Haptics.warning()
            showImportMessage("The backup couldn't be saved on this phone, so nothing was changed. "
                              + "Check there is free space and try again.",
                              afterDialog: true)
        }
    }

    /// Built from what the restore did, so it never claims more than that.
    private func restoreMessage(for summary: ImportExportService.RestoreSummary) -> String {
        var lines: [String] = []
        if summary.restoredProgress {
            lines.append("Your study history has been restored.")
        }
        if summary.questionsAdded > 0 {
            let count = summary.questionsAdded
            lines.append("\(count.formatted()) question\(count == 1 ? " was" : "s were") added.")
        }
        if summary.questionsUpdated > 0 {
            let count = summary.questionsUpdated
            lines.append("\(count.formatted()) edited question\(count == 1 ? " was" : "s were") "
                         + "updated to your version.")
        }
        if summary.bookmarksAdded > 0 {
            let count = summary.bookmarksAdded
            lines.append("\(count.formatted()) bookmark\(count == 1 ? " was" : "s were") added.")
        }
        if summary.restoredSettings {
            lines.append("Your settings are set from the file.")
        }
        return lines.isEmpty
            ? "The file had nothing new for this phone, so nothing changed."
            : lines.joined(separator: " ")
    }

    /// An alert straight after a confirmation dialog can be dropped while the
    /// dialog is still closing, so that case waits a moment.
    private func showImportMessage(_ message: String, afterDialog: Bool = false) {
        importMessage = message
        guard afterDialog else {
            showingImportAlert = true
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { showingImportAlert = true }
    }

    // MARK: Help and about

    private var aboutSection: some View {
        settingsSection("Help and about", id: .about) {
            VStack(alignment: .leading, spacing: 14) {
                Button {
                    Haptics.tap()
                    store.showGuide = true
                    store.requestedTab = .study
                } label: {
                    settingsRow(symbol: "questionmark.circle",
                                title: "Show the app guide",
                                subtitle: "A short tour of the Study screen and the widgets.",
                                tint: Palette.accent)
                }
                .buttonStyle(.plain)

                rowDivider

                Button {
                    Haptics.tap()
                    store.whatsNewFromSettings = true
                    store.showWhatsNew = true
                } label: {
                    settingsRow(symbol: "sparkles",
                                title: "What's new",
                                subtitle: "What this version of Glass added.",
                                tint: Palette.accent)
                }
                .buttonStyle(.plain)

                rowDivider

                // Keep the accepted notice available for later review.
                NavigationLink {
                    PrivacyPolicyScreen()
                } label: {
                    navRow(symbol: "lock.shield",
                           tint: Palette.success,
                           title: "Privacy notice",
                           value: settings.acceptedPrivacyAt
                               .map { "Accepted \($0.formatted(date: .abbreviated, time: .omitted))" }
                               ?? "Updated \(PrivacyPolicy.lastUpdated)")
                }
                .buttonStyle(.plain)

                rowDivider

                NavigationLink {
                    LicencesView()
                } label: {
                    navRow(symbol: "doc.text",
                           tint: Palette.accent,
                           title: "Open-source licences",
                           value: "Notices for the code and fonts Glass is built with")
                }
                .buttonStyle(.plain)

                rowDivider
                aboutRow("Works offline",
                         "Everything works without the internet. AI coaching also runs on this phone.")
                rowDivider
                aboutRow("Sample content",
                         "The bundled questions and roleplays are original practice material written for this app. They are not official DECA Ontario or DECA Inc. competition content. Check the current competitive event guidelines for your event.")
                rowDivider
                aboutRow("Version", AppMetadata.versionDisplay)
            }
        }
    }

    // MARK: Reset

    /// Last on the page and not in the jump bar, so nobody lands on it by
    /// scrolling past something else. Both still confirm before acting.
    private var resetSection: some View {
        settingsSection("Start over",
                        subtitle: "Both ask before deleting anything. Neither can be undone.") {
            VStack(spacing: 14) {
                Button {
                    Haptics.tap()
                    showingResetConfirm = true
                } label: {
                    settingsRow(symbol: "arrow.counterclockwise",
                                title: "Reset progress",
                                subtitle: "Clears your study history. Keeps your questions.",
                                tint: Palette.emphasis)
                }
                .buttonStyle(.plain)

                rowDivider

                Button {
                    Haptics.tap()
                    showingResetEverythingConfirm = true
                } label: {
                    settingsRow(symbol: "trash",
                                title: "Erase everything",
                                subtitle: "Everything you've added or earned, including coins.",
                                tint: Palette.danger,
                                titleTint: Palette.danger)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func aboutRow(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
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

    // MARK: Rows
    //
    // Every row on this screen is one of three shapes, and the shape says what
    // it does: a chevron opens a screen, a switch turns something on, and a
    // row with neither does something when tapped. All three share the same
    // 24pt icon column, so titles line up down the whole page.

    private var rowDivider: some View {
        Divider().overlay(Palette.stroke)
    }

    private func rowIcon(_ symbol: String, tint: Color) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: 24)
            .decorative()
    }

    /// Opens a screen. The value line says what is set now, so the page can be
    /// read without opening anything.
    private func navRow(symbol: String, tint: Color, title: String, value: String) -> some View {
        HStack(spacing: 12) {
            rowIcon(symbol, tint: tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.appCallout)
                    .foregroundStyle(Palette.textPrimary)
                Text(value)
                    .font(.appCaption)
                    .foregroundStyle(Palette.textSecondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Palette.textTertiary)
                .decorative()
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func toggleRow(symbol: String,
                           tint: Color,
                           title: String,
                           detail: String,
                           isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            HStack(spacing: 12) {
                rowIcon(symbol, tint: tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.appCallout)
                        .foregroundStyle(Palette.textPrimary)
                    Text(detail)
                        .font(.appCaption)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .tint(Palette.accent)
    }

    /// Does something when tapped.
    private func settingsRow(symbol: String,
                             title: String,
                             subtitle: String,
                             tint: Color,
                             titleTint: Color = Palette.textPrimary) -> some View {
        HStack(spacing: 12) {
            rowIcon(symbol, tint: tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.appCallout)
                    .foregroundStyle(titleTint)
                Text(subtitle)
                    .font(.appCaption)
                    .foregroundStyle(Palette.textSecondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func settingsSection<Content: View>(_ title: String,
                                                subtitle: String? = nil,
                                                id: SettingsGroup? = nil,
                                                @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Metrics.headerGap) {
            SectionHeader(title: title, subtitle: subtitle)
            content().appCard()
        }
        .id(id)
    }
}

// MARK: - Event settings

/// The event picker on a screen of its own. It is a search field with a
/// suggestion list, which made it the tallest thing on the Settings page and
/// pushed everything below it out of reach.
struct EventSettingsView: View {
    @EnvironmentObject private var store: AppStore

    private var settings: UserSettings { store.settings }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Type your event's code, like PBM, or part of its name. Your event decides what the Study screen says about regionals and provincials, and whether a Quick Think goal appears.")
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

                ClusterQuizCard(title: "Take the cluster quiz",
                                detail: "8 short questions show your top 3 clusters. You can then find an event in the one you pick.") {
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
            ClusterQuizView { cluster, event in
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
        font("Instrument Serif", use: "Headings and large figures.", file: "OFL-InstrumentSerif"),
        font("Manrope", use: "Body text.", file: "OFL-Manrope"),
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
