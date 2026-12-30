//
//  JudgeQuestionStep.swift
//  LCVI DECA Study App
//
//  The judge's questions, one at a time with a minute for each, and the list
//  of them on the review.
//

import SwiftUI

struct JudgeQuestionStep: View {
    let questions: [JudgeQuestion]
    @Binding var index: Int
    @Binding var answers: [String: String]
    /// What the talk left on its clock.
    let secondsLeft: TimeInterval
    @ObservedObject var recorder: VoiceRecorder
    let subject: String
    let title: String
    let onFinish: () -> Void

    @Environment(\.glassReduceMotion) private var reduceMotion
    @StateObject private var timer = CountdownTimer(minutes: JudgeQuestions.secondsToAnswer / 60)
    @State private var showsTip = false

    private var question: JudgeQuestion? { questions.indices.contains(index) ? questions[index] : nil }
    private var isLast: Bool { index + 1 >= questions.count }

    var body: some View {
        VStack(spacing: Metrics.tileGap) {
            if let question {
                card(question)

                TimerControl(timer: timer, title: "Your answer")
                    .appCard(padding: 20)

                RecorderCard(recorder: recorder, subject: subject, title: title) {
                    if !timer.isRunning { timer.start() }
                }

                PageSection(title: "Type your answer") {
                    TextEditor(text: answer(to: question))
                        .font(.appCallout)
                        .frame(minHeight: 110)
                        .scrollContentBackground(.hidden)
                        .padding(6)
                        .background(Palette.cardSunken)
                        .clipShape(RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous))
                        .accessibilityLabel("Your answer")
                        .padding(.bottom, 14)
                }

                PageNote(timeNote)

                PrimaryButton(title: isLast ? "Finish and review" : "Next question",
                              systemImage: isLast ? "checkmark" : "arrow.right") {
                    if isLast { timer.pause(); onFinish() } else { next() }
                }
            }
        }
        .onAppear {
            timer.warningMarks = [10]
            timer.start()
        }
        .onDisappear { timer.pause() }
    }

    private func card(_ question: JudgeQuestion) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("The judge asks")
                Spacer(minLength: 8)
                Text("\(index + 1) of \(questions.count)")
            }
            .font(.appFootnote.weight(.medium))
            .foregroundStyle(Palette.textSecondary)

            Text(question.text)
                .font(.appStem)
                .foregroundStyle(Palette.textPrimary)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            if showsTip {
                VStack(alignment: .leading, spacing: 4) {
                    Text("A good answer")
                        .font(.appFootnote.weight(.medium))
                        .foregroundStyle(Palette.textSecondary)
                    Text(question.tip)
                        .font(.appCallout)
                        .foregroundStyle(Palette.textPrimary)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                .transition(.opacity)
            } else {
                PageNoteButton(title: "Show what a good answer does") {
                    withAnimation(reduceMotion ? nil : Motion.gentle) { showsTip = true }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard(padding: 20)
        .id(question.id)
        .transition(.opacity)
    }

    private var timeNote: String {
        let whole = Int(secondsLeft.rounded())
        guard whole >= 30 else {
            return "Your presentation used all its time. Questions come out of the same time on the day, so leave a minute or two."
        }
        return "Your presentation left \(whole / 60):\(String(format: "%02d", whole % 60)) for questions. These were written for Glass, not taken from an event."
    }

    private func answer(to question: JudgeQuestion) -> Binding<String> {
        Binding(get: { answers[question.id] ?? "" }, set: { answers[question.id] = $0 })
    }

    private func next() {
        Haptics.tap()
        timer.reset()
        withAnimation(reduceMotion ? nil : Motion.snappy) {
            showsTip = false
            index += 1
        }
        timer.start()
    }
}

/// On the review: what was asked, what was typed, and what a good answer does.
struct JudgeAskedCard: View {
    let questions: [JudgeQuestion]
    let answers: [String: String]

    var body: some View {
        PageSection(title: "The judge asked") {
            ForEach(Array(questions.enumerated()), id: \.element.id) { index, question in
                if index > 0 { RowLine() }
                VStack(alignment: .leading, spacing: 6) {
                    Text(question.text)
                        .font(.appCallout.weight(.medium))
                        .foregroundStyle(Palette.textPrimary)
                    let typed = (answers[question.id] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    if !typed.isEmpty {
                        Text("You wrote: \(typed)")
                            .font(.appCallout)
                            .foregroundStyle(Palette.textPrimary)
                    }
                    Text("A good answer: \(question.tip)")
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 12)
                .accessibilityElement(children: .combine)
            }
        }
    }
}
