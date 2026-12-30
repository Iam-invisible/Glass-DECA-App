//
//  QuestionBankManagerView.swift
//  LCVI DECA Study App
//
//  Manual entry, bulk paste, CSV/JSON import, editing, deletion and export.
//

import SwiftUI
import UniformTypeIdentifiers

struct QuestionBankManagerView: View {
    @EnvironmentObject private var store: AppStore

    @State private var searchText = ""
    @State private var clusterFilter: DECACluster?
    @State private var showBookmarkedOnly = false
    @State private var editing: QuestionData?
    @State private var creatingNew = false
    @State private var showingBulk = false
    @State private var showingFileImporter = false
    @State private var importReport: ImportReport?
    @State private var showingReport = false
    @State private var exportURL: URL?
    @State private var showingShare = false
    @State private var pendingDelete: QuestionData?
    @State private var message: String?
    @State private var showingMessage = false

    /// The rows on screen: the first `pageLimit` questions that match, newest
    /// first. The screen used to read all 7,500 questions when it opened
    /// and lowercase every one of them three times per keystroke; now the
    /// store filters and counts, and only the rows shown are read in full.
    @State private var page: [QuestionData] = []
    /// The first page loads in a task after the screen appears; until it has,
    /// an empty page means "not loaded", not "nothing matches".
    @State private var hasLoaded = false
    @State private var pageLimit = QuestionBankManagerView.pageSize
    /// How many questions match the search and filters, shown or not.
    @State private var matchingCount = 0
    @State private var totalCount = 0
    @State private var bookmarkCount = 0
    /// The search `page` was last built for, so a change of filter does not
    /// wait out the typing debounce.
    @State private var appliedSearch = ""

    private static let pageSize = 100

    private struct FilterKey: Equatable {
        let search: String
        let cluster: DECACluster?
        let bookmarkedOnly: Bool
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: Metrics.tileGap) {
                toolbarCard

                if totalCount == 0 {
                    EmptyStateView(systemImage: "tray",
                                   title: "No questions yet",
                                   message: "Add or import a question bank to start practising.",
                                   actionTitle: "Add a question") { creatingNew = true }
                        .appCard()
                } else if !hasLoaded {
                    Color.clear.frame(height: 1)
                } else if page.isEmpty {
                    EmptyStateView(systemImage: "magnifyingglass",
                                   title: "Nothing matches",
                                   message: "Try a different search or clear the cluster filter.")
                        .appCard()
                } else {
                    ForEach(page) { question in
                        QuestionRow(question: question,
                                    onEdit: { editing = question },
                                    onBookmark: { toggleBookmark(question) },
                                    onDelete: { pendingDelete = question })
                    }
                    if matchingCount > page.count {
                        SecondaryButton(title: "Show more", systemImage: "chevron.down") {
                            pageLimit += Self.pageSize
                            loadPage()
                        }
                    }
                }
            }
            .padding(Metrics.tileGap)
            .padding(.bottom, 20)
        }
        .appCanvas()
        .bluePage("Question bank") {
            Menu {
                Button { creatingNew = true } label: { Label("Add question", systemImage: "plus") }
                Button { showingBulk = true } label: { Label("Bulk paste", systemImage: "doc.on.clipboard") }
                Button { showingFileImporter = true } label: { Label("Import CSV or JSON", systemImage: "square.and.arrow.down") }
                Divider()
                Button { exportJSON() } label: { Label("Export as JSON", systemImage: "square.and.arrow.up") }
                Button { exportCSV() } label: { Label("Export as CSV", systemImage: "tablecells") }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(Circle().fill(.white.opacity(0.16)))
            }
            .accessibilityLabel("Question bank actions")
        }
        // Runs when the screen appears, then again on every change of search
        // or filter. Restarted, and so cancelled, by each keystroke, so the
        // search runs once typing pauses rather than once per character.
        .task(id: FilterKey(search: searchText,
                            cluster: clusterFilter,
                            bookmarkedOnly: showBookmarkedOnly)) {
            if !searchText.isEmpty && searchText != appliedSearch {
                try? await Task.sleep(nanoseconds: 200_000_000)
                guard !Task.isCancelled else { return }
            }
            pageLimit = Self.pageSize
            loadPage()
        }
        // Counts only: the task above loads the rows when the screen appears.
        .onAppear {
            refreshCounts()
            store.refresh()
        }
        .sheet(isPresented: $creatingNew) {
            NavigationStack {
                QuestionEditorView(question: nil) { saved in
                    store.bank.add(saved)
                    reload()
                }
            }
            .environmentObject(store)
        }
        .sheet(item: $editing) { question in
            NavigationStack {
                QuestionEditorView(question: question) { saved in
                    store.bank.update(saved)
                    reload()
                }
            }
            .environmentObject(store)
        }
        .sheet(isPresented: $showingBulk) {
            NavigationStack {
                BulkImportView { report in
                    importReport = report
                    showingBulk = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { showingReport = true }
                }
            }
            .environmentObject(store)
        }
        .sheet(isPresented: $showingReport) {
            if let importReport {
                NavigationStack {
                    ImportReportView(report: importReport) { committed in
                        showingReport = false
                        reload()
                        message = "Imported \(committed) question\(committed == 1 ? "" : "s")."
                        showingMessage = true
                    }
                }
                .environmentObject(store)
            }
        }
        .sheet(isPresented: $showingShare) {
            if let exportURL { ShareSheet(items: [exportURL]) }
        }
        .fileImporter(isPresented: $showingFileImporter,
                      allowedContentTypes: [.json, .commaSeparatedText, .plainText],
                      allowsMultipleSelection: false) { result in
            handleFileImport(result)
        }
        .alert("Question bank", isPresented: $showingMessage) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(message ?? "")
        }
        .confirmationDialog("Delete this question?",
                            isPresented: Binding(get: { pendingDelete != nil },
                                                 set: { if !$0 { pendingDelete = nil } }),
                            titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                if let pendingDelete {
                    store.bank.delete(id: pendingDelete.id)
                    Haptics.warning()
                    reload()
                }
                pendingDelete = nil
            }
            Button("Cancel", role: .cancel) { pendingDelete = nil }
        } message: {
            Text("Its review history and any mistake record are removed too. This can't be undone.")
        }
    }

    // MARK: Toolbar card

    private var toolbarCard: some View {
        PageSection {
            SearchField(placeholder: "Search questions", text: $searchText)
                .frame(minHeight: 60)
            RowLine()
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(totalCount.formatted()) question\(totalCount == 1 ? "" : "s")")
                        .font(.appBodyMedium)
                        .foregroundStyle(Palette.textPrimary)
                    Text(matchingCount > page.count
                         ? "Showing \(page.count.formatted()) of \(matchingCount.formatted())"
                         : "\(matchingCount.formatted()) shown")
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Menu {
                    Button("All clusters") { clusterFilter = nil }
                    ForEach(DECACluster.allCases) { cluster in
                        Button(cluster.shortName) { clusterFilter = cluster }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(clusterFilter?.shortName ?? "All clusters")
                            .font(.appFootnote.weight(.semibold))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10, weight: .bold))
                            .decorative()
                    }
                    .foregroundStyle(clusterFilter == nil ? Palette.textPrimary : Palette.canvas)
                    .padding(.horizontal, 16)
                    .relaxedFrame(height: 44)
                    .background(Capsule(style: .continuous)
                        .fill(clusterFilter == nil ? Palette.cardSunken : Palette.textPrimary))
                }
            }
            .padding(.vertical, 10)
            RowLine()
            SwitchRow(title: "Bookmarked only",
                      detail: "\(bookmarkCount.formatted()) bookmarked",
                      isOn: $showBookmarkedOnly)
            RowLine()
            AdaptiveStack(horizontalSpacing: 6, verticalSpacing: 6) {
                SecondaryButton(title: "Add", systemImage: "plus") { creatingNew = true }
                SecondaryButton(title: "Bulk paste") { showingBulk = true }
            }
            .padding(.vertical, 12)
        }
    }

    // MARK: Actions

    /// After an add, edit, delete or import. Keeps the rows already paged in,
    /// so saving an edit far down the list does not collapse it.
    private func reload() {
        refreshCounts()
        loadPage()
        store.refresh()
    }

    private func refreshCounts() {
        totalCount = store.bank.questionCount()
        bookmarkCount = store.bank.bookmarkedCount()
    }

    /// Reads the rows for the current search, cluster and bookmark settings.
    private func loadPage() {
        let result = store.bank.questionPage(search: searchText,
                                             cluster: clusterFilter,
                                             bookmarkedOnly: showBookmarkedOnly,
                                             limit: pageLimit)
        page = result.questions
        matchingCount = result.matching
        hasLoaded = true
        appliedSearch = searchText
    }

    private func toggleBookmark(_ question: QuestionData) {
        guard let bookmarked = store.bank.toggleBookmark(questionID: question.id) else { return }
        Haptics.select()
        bookmarkCount = store.bank.bookmarkedCount()
        withAnimation(Motion.quick) {
            if showBookmarkedOnly {
                // Re-read, so the list drops the row it no longer holds.
                loadPage()
            } else if let index = page.firstIndex(where: { $0.id == question.id }) {
                page[index].isBookmarked = bookmarked
            }
        }
        store.refresh()
    }

    private func exportJSON() {
        var bundle = store.importExport.makeExport(includeProgress: false,
                                                   includeSettings: false,
                                                   settings: store.settings,
                                                   streak: store.streakStore.state)
        bundle.progress = nil
        guard let url = store.importExport.writeExportFile(bundle) else { return }
        exportURL = url
        showingShare = true
    }

    private func exportCSV() {
        guard let url = store.importExport.writeCSVFile() else { return }
        exportURL = url
        showingShare = true
    }

    private func handleFileImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }

            // Size-checked before it is read: an unbounded file here is held
            // in memory whole and then parsed on the main thread.
            let data: Data
            switch ImportExportService.readPickedFile(url, limit: ImportExportService.questionFileSizeLimit) {
            case .success(let read):
                data = read
            case .failure(.tooLarge):
                message = "That file is too large to import."
                showingMessage = true
                return
            case .failure(.unreadable):
                message = "That file couldn't be read."
                showingMessage = true
                return
            }

            let report: ImportReport
            if url.pathExtension.lowercased() == "json" {
                report = store.importExport.parseJSON(data, defaultCluster: store.settings.cluster)
            } else if let text = String(data: data, encoding: .utf8) {
                report = url.pathExtension.lowercased() == "csv"
                    ? store.importExport.parseCSV(text, defaultCluster: store.settings.cluster)
                    : store.importExport.parseBulkText(text, defaultCluster: store.settings.cluster)
            } else {
                message = "That file isn't readable text."
                showingMessage = true
                return
            }

            importReport = report
            showingReport = true

        case .failure(let error):
            message = error.localizedDescription
            showingMessage = true
        }
    }
}

// MARK: - Row

private struct QuestionRow: View {
    let question: QuestionData
    let onEdit: () -> Void
    let onBookmark: () -> Void
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Text([question.cluster.shortName, question.difficulty.title, question.isSample ? "Sample" : nil]
                    .compactMap { $0 }.joined(separator: " · "))
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button(action: onBookmark) {
                    Image(systemName: question.isBookmarked ? "bookmark.fill" : "bookmark")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(question.isBookmarked ? Palette.emphasis : Palette.textPrimary)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(question.isBookmarked ? Palette.emphasisSoft : Palette.cardSunken))
                        .hitTarget()
                }
                .buttonStyle(PressableButtonStyle(scale: 0.94, haptic: false))
                .accessibilityLabel(question.isBookmarked ? "Remove bookmark" : "Bookmark question")
                Menu {
                    Button { onEdit() } label: { Label("Edit", systemImage: "pencil") }
                    Button(role: .destructive) { onDelete() } label: { Label("Delete", systemImage: "trash") }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Palette.textPrimary)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(Palette.cardSunken))
                        .hitTarget()
                }
                .accessibilityLabel("Question actions")
            }

            Text(question.text)
                .font(.appBodyMedium)
                .lineSpacing(3)
                .foregroundStyle(Palette.textPrimary)
                .multilineTextAlignment(.leading)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)

            Text((["Answer \(question.correctLetter)"] + question.tags.prefix(3)).joined(separator: " · "))
                .font(.appFootnote)
                .foregroundStyle(Palette.textSecondary)
                .lineLimit(2)

            RowLine()
            ContentReportButton(report: .question(question))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
        .accessibilityElement(children: .contain)
    }
}

// MARK: - Editor

struct QuestionEditorView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    let existing: QuestionData?
    let onSave: (QuestionData) -> Void

    @State private var text = ""
    @State private var choices = ["", "", "", ""]
    @State private var correctIndex = 0
    @State private var explanation = ""
    @State private var cluster: DECACluster = .marketing
    @State private var examType = ""
    @State private var difficulty: Difficulty = .medium
    @State private var tagsText = ""
    @State private var indicatorsText = ""
    @State private var duplicateWarning: String?

    init(question: QuestionData?, onSave: @escaping (QuestionData) -> Void) {
        self.existing = question
        self.onSave = onSave
    }

    private var isValid: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && choices.allSatisfy { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Metrics.tileGap) {
                PageSection(title: "Question") {
                    TextEditor(text: $text)
                        .font(.appBody)
                        .frame(minHeight: 110)
                        .fieldPlate()
                        .accessibilityLabel("Question text")
                        .padding(.top, 6)
                        .padding(.bottom, 14)
                }

                PageSection(title: "Answers") {
                    Text("Tap a letter to mark the correct answer.")
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                    VStack(spacing: 8) {
                        ForEach(0..<4, id: \.self) { index in
                            HStack(spacing: 10) {
                                Button {
                                    Haptics.select()
                                    withAnimation(Motion.quick) { correctIndex = index }
                                } label: {
                                    Text(AnswerLetter(rawValue: index)?.label ?? "")
                                        .font(.appSans(16, weight: .semibold))
                                        .foregroundStyle(correctIndex == index ? Palette.card : Palette.textPrimary)
                                        .frame(width: 44, height: 44)
                                        .background(Circle().fill(correctIndex == index
                                                                  ? Palette.success : Palette.cardSunken))
                                }
                                .buttonStyle(PressableButtonStyle(haptic: false))
                                .accessibilityLabel("Mark option \(AnswerLetter(rawValue: index)?.label ?? "") correct")
                                .accessibilityAddTraits(correctIndex == index ? [.isSelected, .isButton] : .isButton)

                                TextField("Answer \(AnswerLetter(rawValue: index)?.label ?? "")",
                                          text: $choices[index], axis: .vertical)
                                    .font(.appCallout)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 11)
                                    .background(RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                                        .fill(Palette.cardSunken))
                            }
                        }
                    }
                    .padding(.vertical, 14)
                }

                PageSection(title: "Explanation", note: "Optional") {
                    TextEditor(text: $explanation)
                        .font(.appCallout)
                        .frame(minHeight: 90)
                        .fieldPlate()
                        .accessibilityLabel("Explanation")
                        .padding(.top, 6)
                        .padding(.bottom, 14)
                }

                PageSection(title: "Where it belongs") {
                    HStack {
                        Text("Cluster").font(.appBodyMedium).foregroundStyle(Palette.textPrimary)
                        Spacer(minLength: 8)
                        AppMenuPicker("Cluster", selection: $cluster,
                                      options: DECACluster.allCases) { $0.shortName }
                    }
                    .frame(minHeight: 60)
                    RowLine()
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Difficulty").font(.appBodyMedium).foregroundStyle(Palette.textPrimary)
                        AppSegmentedPicker("Difficulty", selection: $difficulty,
                                           options: Difficulty.allCases) { $0.title }
                    }
                    .padding(.vertical, 14)
                    RowLine()
                    textRow("Exam type (optional)", $examType)
                    RowLine()
                    textRow("Tags, comma separated", $tagsText).autocorrectionDisabled()
                    RowLine()
                    textRow("Performance indicators, comma separated", $indicatorsText).autocorrectionDisabled()
                }

                if let duplicateWarning {
                    InfoBanner(systemImage: "exclamationmark.triangle",
                               title: "Possible duplicate",
                               message: duplicateWarning,
                               tint: Palette.emphasis)
                }

                PrimaryButton(title: existing == nil ? "Add question" : "Save changes",
                              isEnabled: isValid) {
                    save()
                }
                .padding(.horizontal, 10)
                .padding(.top, 10)
            }
            .padding(Metrics.tileGap)
            .padding(.bottom, 20)
        }
        .appCanvas()
        .bluePage(existing == nil ? "New question" : "Edit question", symbol: "xmark", label: "Cancel") { dismiss() }
        .onAppear(perform: load)
        .onChange(of: text) { _ in checkDuplicate() }
    }

    private func textRow(_ prompt: String, _ text: Binding<String>) -> some View {
        TextField(prompt, text: text)
            .font(.appCallout)
            .frame(minHeight: 56)
    }

    private func load() {
        guard let existing else {
            cluster = store.settings.cluster
            return
        }
        text = existing.text
        choices = existing.choices.count == 4 ? existing.choices : ["", "", "", ""]
        correctIndex = existing.correctIndex
        explanation = existing.explanation
        cluster = existing.cluster
        examType = existing.examType
        difficulty = existing.difficulty
        tagsText = existing.tags.joined(separator: ", ")
        indicatorsText = existing.performanceIndicators.joined(separator: ", ")
    }

    private func checkDuplicate() {
        guard text.count > 12 else { duplicateWarning = nil; return }
        let candidate = build()
        if let dupe = store.bank.duplicate(of: candidate, excluding: existing?.id) {
            duplicateWarning = "A question with almost identical wording already exists: \"\(String(dupe.text.prefix(70)))...\""
        } else {
            duplicateWarning = nil
        }
    }

    private func build() -> QuestionData {
        let trimmedChoices = choices.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        var data = QuestionData(
            id: existing?.id ?? UUID(),
            text: text.trimmingCharacters(in: .whitespacesAndNewlines),
            choices: trimmedChoices,
            correctIndex: correctIndex,
            explanation: explanation.trimmingCharacters(in: .whitespacesAndNewlines),
            // The per-choice lines explain these exact choices, so they stay
            // while the choices and the answer do and go when either changes.
            choiceRationales: existing.flatMap {
                $0.choices == trimmedChoices && $0.correctIndex == correctIndex ? $0.choiceRationales : nil
            } ?? [],
            cluster: cluster,
            examType: examType.isEmpty ? cluster.examName : examType,
            difficulty: difficulty,
            tags: splitList(tagsText),
            performanceIndicators: splitList(indicatorsText),
            isSample: existing?.isSample ?? false,
            isBookmarked: existing?.isBookmarked ?? false
        )
        // An edited bundled question is the student's own from here. Left
        // marked as a sample, the next content update would overwrite it.
        if let existing, existing.isSample, Self.contentDiffers(data, existing) {
            data.isSample = false
        }
        return data
    }

    private static func contentDiffers(_ a: QuestionData, _ b: QuestionData) -> Bool {
        a.text != b.text || a.choices != b.choices || a.correctIndex != b.correctIndex
            || a.explanation != b.explanation || a.cluster != b.cluster
            || a.examType != b.examType || a.difficulty != b.difficulty
            || a.tags != b.tags || a.performanceIndicators != b.performanceIndicators
    }

    private func splitList(_ raw: String) -> [String] {
        raw.components(separatedBy: CharacterSet(charactersIn: ",;"))
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    private func save() {
        Haptics.success()
        onSave(build())
        dismiss()
    }
}
