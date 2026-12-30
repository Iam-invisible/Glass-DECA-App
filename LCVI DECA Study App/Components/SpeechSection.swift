//
//  SpeechSection.swift
//  LCVI DECA Study App
//
//  Under a recording: a way to check how it was spoken, then what was found.
//  Drawn only on a phone that can do it without sending the sound anywhere.
//

import SwiftUI

struct SpeechSection: View {
    let recording: Recording

    @EnvironmentObject private var store: AppStore
    @ObservedObject private var reader = SpeechReader.shared
    @Environment(\.glassReduceMotion) private var reduceMotion
    /// Said before iOS asks, because its own message says the sound goes to
    /// Apple.
    @State private var isExplaining = false
    @State private var showsText = false

    var body: some View {
        if let report = recording.report {
            findings(report)
        } else if recording.seconds >= SpeechReport.shortest, reader.isAvailable {
            ask
        }
    }

    // MARK: Before

    @ViewBuilder private var ask: some View {
        if reader.reading == recording.id {
            AIThinkingRow(label: "Checking how you spoke")
        } else if reader.isRefused {
            note("Glass cannot use speech recognition. Allow it in iPhone Settings to check how you spoke.")
            PageNoteButton(title: "Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
        } else if isExplaining {
            note("Your phone will ask to use speech recognition, and its message says the sound may be sent to Apple. Glass only allows the kind that runs on this phone, so your recording is not sent.")
            PageNoteButton(title: "Continue") {
                isExplaining = false
                reader.read(recording, store: store.recordings)
            }
        } else {
            if reader.failed == recording.id {
                note("Your phone could not make out this recording. Try again, or record closer to the microphone.")
            }
            PageNoteButton(title: "Check how you spoke") {
                if reader.needsToAsk {
                    withAnimation(reduceMotion ? nil : Motion.gentle) { isExplaining = true }
                } else {
                    reader.read(recording, store: store.recordings)
                }
            }
            .disabled(reader.reading != nil)
        }
    }

    // MARK: After

    private func findings(_ report: SpeechReport) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            finding("Pace", "\(report.wordsPerMinute) words a minute", pace(report.wordsPerMinute))

            finding("Words you leaned on",
                    report.fillers.isEmpty ? "None stood out"
                        : report.fillers.prefix(4).map { "\u{201C}\($0.phrase)\u{201D} \($0.count) times" }.joined(separator: ", "),
                    "Your phone often leaves out \u{201C}um\u{201D} and \u{201C}uh\u{201D}, so listen for those yourself.")

            if !indicators.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    label("Indicators")
                    ForEach(indicators, id: \.code) { item in
                        let heard = report.heard(item.cues)
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Image(systemName: heard.isEmpty ? "circle" : "checkmark.circle.fill")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(heard.isEmpty ? Palette.textSecondary : Palette.textPrimary)
                                .decorative()
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.text).font(.appCallout).foregroundStyle(Palette.textPrimary)
                                Text(heard.isEmpty ? "No related words heard" : "Related words heard")
                                    .font(.appFootnote).foregroundStyle(Palette.textSecondary)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                    note("This looks for common words on each topic. It cannot tell how well you explained one, and it misses other wording.")
                }
            }

            if showsText {
                VStack(alignment: .leading, spacing: 6) {
                    label("What your phone heard")
                    Text(report.text)
                        .font(.appCallout)
                        .foregroundStyle(Palette.textPrimary)
                        .lineSpacing(3)
                        .textSelection(.enabled)
                }
                .transition(.opacity)
            } else {
                PageNoteButton(title: "Show what your phone heard") {
                    withAnimation(reduceMotion ? nil : Motion.gentle) { showsText = true }
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, 6)
    }

    private func finding(_ title: String, _ value: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            label(title)
            Text(value).font(.appBodyMedium).foregroundStyle(Palette.textPrimary)
            note(detail)
        }
        .accessibilityElement(children: .combine)
    }

    private func label(_ text: String) -> some View {
        Text(text).font(.appFootnote.weight(.medium)).foregroundStyle(Palette.textSecondary)
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.appFootnote)
            .foregroundStyle(Palette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func pace(_ words: Int) -> String {
        let range = "\(SpeechReport.comfortable.lowerBound) to \(SpeechReport.comfortable.upperBound)"
        if words > SpeechReport.comfortable.upperBound { return "That is quick. Around \(range) is easier to follow." }
        if words < SpeechReport.comfortable.lowerBound { return "That is slow, or has long pauses. Around \(range) is comfortable." }
        return "That is comfortable to listen to."
    }

    /// The indicators of the roleplay this is a recording of. A prepared
    /// presentation is not scored on them.
    private var indicators: [(code: String, text: String, cues: [String])] {
        let prefix = "roleplay-"
        guard recording.subject.hasPrefix(prefix),
              let id = UUID(uuidString: String(recording.subject.dropFirst(prefix.count))),
              let prompt = store.bank.roleplay(for: id) else { return [] }
        return prompt.performanceIndicators.compactMap { code in
            guard let entry = JudgeQuestions.byCode[code], let text = SeedIndicators.text(forCode: code) else { return nil }
            return (code, text, entry.cues)
        }
    }
}
