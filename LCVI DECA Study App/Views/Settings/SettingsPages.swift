//
//  SettingsPages.swift
//  LCVI DECA Study App
//
//  The pages behind the rows on Settings. Each one owns its own state, so a
//  change made on it redraws it without going through the screen underneath.
//

import SwiftUI
import UniformTypeIdentifiers

// MARK: - Shared pieces

/// A pushed page holding cards.
private struct SettingsPage<Content: View>: View {
    let title: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollView {
            VStack(spacing: 4) { content() }
                .padding(.horizontal, 12)
                .padding(.vertical, 14)
        }
        .appCanvas()
        .navigationTitle(title)
        .toolbar(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct SettingsCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content() }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 6)
            .appCard(fill: Palette.cardRaised)
    }
}

/// Between two rows. Not `stroke`: that is 1.1:1 on this fill in dark mode.
private struct RowLine: View {
    var body: some View {
        Rectangle().fill(Palette.strokeStrong.opacity(0.5)).frame(height: 1).decorative()
    }
}

/// A row's name, with a line under it saying what it does or how it is set.
private struct RowText: View {
    let title: String
    var detail: String? = nil
    var tint: Color = Palette.textPrimary

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.appBodyMedium)
                .foregroundStyle(tint)
            if let detail {
                Text(detail)
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
            }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private extension View {
    func settingsRow() -> some View {
        padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
            .contentShape(Rectangle())
    }
}

private struct ToggleRow: View {
    let title: String
    let detail: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) { RowText(title: title, detail: detail) }
            .tint(Palette.accent)
            .settingsRow()
    }
}

/// Does something when tapped.
private struct ActionRow: View {
    let title: String
    var detail: String? = nil
    var tint: Color = Palette.textPrimary
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            RowText(title: title, detail: detail, tint: tint).settingsRow()
        }
        .buttonStyle(PressableButtonStyle(scale: 0.985, haptic: false))
        .accessibilityElement(children: .combine)
    }
}

/// Opens another page.
private struct LinkRow<Destination: View>: View {
    let title: String
    var detail: String? = nil
    @ViewBuilder var destination: () -> Destination

    var body: some View {
        NavigationLink(destination: destination) {
            HStack(spacing: 12) {
                RowText(title: title, detail: detail)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Palette.textSecondary)
                    .decorative()
            }
            .settingsRow()
        }
        .buttonStyle(PressableButtonStyle(scale: 0.985))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Reminders

struct ReminderSettingsView: View {
    @EnvironmentObject private var store: AppStore
    @State private var notificationDenied = false

    private var settings: UserSettings { store.settings }

    var body: some View {
        SettingsPage(title: "Reminders") {
            SettingsCard {
                ToggleRow(title: "Daily reminder",
                          detail: "Skipped on days you've already met your goal.",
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
                        .padding(.bottom, 14)
                }
            }

            if settings.remindersEnabled {
                SettingsCard {
                    VStack(alignment: .leading, spacing: 10) {
                        RowText(title: "Time")
                        AppTimePicker(hour: Binding(get: { settings.reminderHour },
                                                    set: { settings.reminderHour = $0; syncNotifications() }),
                                      minute: Binding(get: { settings.reminderMinute },
                                                      set: { settings.reminderMinute = $0; syncNotifications() }))
                    }
                    .padding(.vertical, 14)

                    RowLine()

                    VStack(alignment: .leading, spacing: 10) {
                        RowText(title: "Wording")
                        AppSegmentedPicker("Reminder wording",
                                           selection: Binding(get: { settings.reminderStyle },
                                                              set: { settings.reminderStyle = $0; syncNotifications() }),
                                           options: ReminderStyle.allCases) { $0.title }
                        Text("Example: \"\(settings.reminderStyle.body(goal: settings.dailyGoal))\"")
                            .font(.appFootnote)
                            .foregroundStyle(Palette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 14)
                }
            }
        }
        .animation(Motion.snappy, value: settings.remindersEnabled)
        // Follows iOS rather than only the last request: shown while reminders
        // are on and iOS has Glass's notifications off, kept after a refused
        // request so the switch staying off is explained, and gone once they
        // are allowed.
        .onReceive(store.notifications.$authState) { state in
            notificationDenied = state == .denied && (settings.remindersEnabled || notificationDenied)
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
}

// MARK: - Sound and haptics

struct FeedbackSettingsView: View {
    @EnvironmentObject private var store: AppStore

    private var settings: UserSettings { store.settings }

    var body: some View {
        SettingsPage(title: "Sound and haptics") {
            SettingsCard {
                ToggleRow(title: "Answer sounds",
                          detail: "The silent switch mutes them, and they never stop your music.",
                          isOn: Binding(get: { settings.soundEnabled },
                                        set: { settings.soundEnabled = $0; if $0 { SoundEffects.correct() } }))
                RowLine()
                ToggleRow(title: "Haptics",
                          detail: "Vibrations when you tap and when you answer.",
                          isOn: Binding(get: { settings.hapticsEnabled },
                                        set: { settings.hapticsEnabled = $0; if $0 { Haptics.tap() } }))
                if settings.hapticsEnabled {
                    RowLine()
                    VStack(alignment: .leading, spacing: 10) {
                        RowText(title: "Strength")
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
                    .padding(.vertical, 14)
                }
            }
        }
        .animation(Motion.snappy, value: settings.hapticsEnabled)
    }
}

// MARK: - Appearance

struct AppearanceSettingsView: View {
    @EnvironmentObject private var store: AppStore

    private var settings: UserSettings { store.settings }

    var body: some View {
        SettingsPage(title: "Appearance") {
            SettingsCard {
                VStack(alignment: .leading, spacing: 10) {
                    RowText(title: "Light or dark")
                    AppSegmentedPicker("Light or dark",
                                       selection: Binding(get: { settings.appearance },
                                                          set: { settings.appearance = $0 }),
                                       options: AppearanceMode.allCases) { $0.title }
                }
                .padding(.vertical, 14)
                RowLine()
                ActionRow(title: "Play the launch intro",
                          detail: "You're using \(settings.introStyle.title).") { store.showIntro = true }
                RowLine()
                // Themes and intros are chosen in the Shop, where each one can
                // be previewed and bought.
                ActionRow(title: "Themes and intros",
                          detail: "Change them in the Shop.") { store.requestedTab = .shop }
            }
        }
    }
}

// MARK: - AI coaching

struct AISettingsView: View {
    @EnvironmentObject private var store: AppStore
    @ObservedObject var ai: FoundationModelFeedbackService

    private var settings: UserSettings { store.settings }

    /// Offered where Apple's model cannot run at all, and kept on screen
    /// whenever a model is on disk or on its way, because this card is the
    /// only way to delete it.
    private var showsLocalCoach: Bool {
        LocalModelService.isOffered
            && (ai.availability == .deviceNotSupported
                || ai.availability == .localCoachAvailable
                || store.localModel.state != .notDownloaded)
    }

    var body: some View {
        SettingsPage(title: "AI coaching") {
            SettingsCard {
                // The detail is one of the five required status strings, word
                // for word.
                LinkRow(title: "Status and details", detail: ai.availability.title) { AIStatusView() }

                if ai.availability.isUsable {
                    RowLine()
                    ToggleRow(title: "Use AI coaching",
                              detail: "Feedback on your answers and roleplays, written on this phone.",
                              isOn: Binding(get: { settings.aiEnabled },
                                            set: { settings.aiEnabled = $0; ai.userEnabled = $0 }))
                    if settings.aiEnabled {
                        RowLine()
                        ToggleRow(title: "Explain answers automatically",
                                  detail: "When this is off, tap \"Explain with AI\" when you want help.",
                                  isOn: Binding(get: { settings.aiAutoExplain },
                                                set: { settings.aiAutoExplain = $0 }))
                    }
                }
            }

            if showsLocalCoach {
                SettingsCard {
                    LocalAICoachCard(service: store.localModel, ai: ai, showsIntroCopy: false)
                        .padding(.vertical, 8)
                }
            }
        }
        .animation(Motion.snappy, value: settings.aiEnabled)
    }
}

// MARK: - Backups

struct BackupSettingsView: View {
    @EnvironmentObject private var store: AppStore

    @State private var exportURL: URL?
    @State private var showingShare = false
    @State private var showingImporter = false
    @State private var importMessage: String?
    @State private var showingImportAlert = false
    /// A decoded backup waiting on the student's go-ahead.
    @State private var pendingRestore: ExportBundle?
    @State private var restoreTitle = ""
    @State private var showingRestoreConfirm = false

    private var settings: UserSettings { store.settings }

    var body: some View {
        SettingsPage(title: "Backups") {
            SettingsCard {
                ActionRow(title: "Export backup",
                          detail: "Saves your study history and settings as one file, with the questions you added and your bookmarks. Coins and Shop items are not included.",
                          action: exportBackup)
                RowLine()
                ActionRow(title: "Restore from backup",
                          detail: "Replaces your study history and settings with the file's, and adds its questions and bookmarks. Your coins and Shop items stay, and so do your badges.") {
                    showingImporter = true
                }
            }
        }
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

    private func enableReminders() {
        Task { @MainActor in
            let granted = await store.notifications.requestAuthorization()
            settings.remindersEnabled = granted
            if granted { await store.syncNotifications() }
        }
    }

    private func syncNotifications() {
        Task { await store.syncNotifications() }
    }
}

/// The database files Glass kept after a load failure.
struct RecoverySettingsView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if let recovery = store.persistence.recoveryInfo {
            DataRecoveryView(info: recovery, onDelete: {
                store.persistence.discardRecoveryFiles()
                // Re-publishes, so the row on Settings goes with the files.
                store.refresh()
            })
        } else {
            Color.clear.appCanvas().onAppear { dismiss() }
        }
    }
}

// MARK: - Help and about

struct AboutSettingsView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        SettingsPage(title: "Help and about") {
            SettingsCard {
                ActionRow(title: "Show the app guide") {
                    store.showGuide = true
                    store.requestedTab = .study
                }
                RowLine()
                ActionRow(title: "What's new") {
                    store.whatsNewFromSettings = true
                    store.showWhatsNew = true
                }
                RowLine()
                // Keep the accepted notice available for later review.
                LinkRow(title: "Privacy notice",
                        detail: store.settings.acceptedPrivacyAt
                            .map { "Accepted \($0.formatted(date: .abbreviated, time: .omitted))" }
                            ?? "Updated \(PrivacyPolicy.lastUpdated)") { PrivacyPolicyScreen() }
                RowLine()
                LinkRow(title: "Open-source licences") { LicencesView() }
            }

            SettingsCard {
                fact("Works offline",
                     "Everything works without the internet. AI coaching also runs on this phone.")
                RowLine()
                fact("Sample content",
                     "The bundled questions and roleplays are original practice material written for this app. They are not official DECA Ontario or DECA Inc. competition content. Check the current competitive event guidelines for your event.")
                RowLine()
                fact("Version", AppMetadata.versionDisplay)
            }
        }
    }

    private func fact(_ title: String, _ detail: String) -> some View {
        RowText(title: title, detail: detail)
            .settingsRow()
            .accessibilityElement(children: .combine)
    }
}

// MARK: - Start over

/// Both actions still confirm before deleting anything.
struct StartOverView: View {
    @EnvironmentObject private var store: AppStore

    @State private var showingResetConfirm = false
    @State private var showingResetEverythingConfirm = false

    var body: some View {
        SettingsPage(title: "Start over") {
            SettingsCard {
                ActionRow(title: "Reset progress",
                          detail: "Clears your study history. Keeps your questions.") {
                    showingResetConfirm = true
                }
                RowLine()
                ActionRow(title: "Erase everything",
                          detail: "Everything you've added or earned, including coins.",
                          tint: Palette.danger) {
                    showingResetEverythingConfirm = true
                }
            }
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
            Text("This clears your study history: your streak and calendar, review schedule, mistake notebook, indicator scores, cluster exams, practice history, roleplays, Quick Think answers and badges. Your questions and bookmarks are kept, along with your notes on concepts. Coins and Shop purchases stay too.")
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
        var text = "This deletes your progress, every question or note you've added, "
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
}
