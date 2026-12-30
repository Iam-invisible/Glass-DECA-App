//
//  FriendExamView.swift
//  LCVI DECA Study App
//
//  One paper for two students. One makes a code, the other types it in.
//

import SwiftUI
import UIKit

struct FriendExamView: View {
    let onStart: (MockExamPayload) -> Void

    private enum Side: Hashable { case make, enter }

    @EnvironmentObject private var store: AppStore
    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var side: Side = .make
    @State private var track: StudyTrack
    @State private var questionCount = 100
    @State private var made: MockExamPayload?
    @State private var copied = false
    @State private var typed = ""
    @State private var found: MockExamPayload?
    @State private var problem: String?
    @FocusState private var typing: Bool

    init(track: StudyTrack, onStart: @escaping (MockExamPayload) -> Void) {
        _track = State(initialValue: track)
        self.onStart = onStart
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Metrics.tileGap) {
                AdaptiveStack(horizontalSpacing: 6, verticalSpacing: 6) {
                    PickChip(title: "Make a code", selected: side == .make) { side = .make }
                    PickChip(title: "Enter a code", selected: side == .enter) { side = .enter }
                }
                .padding(.vertical, 6)

                if side == .make { make } else { enter }

                PageNote("The code holds the exam's settings, so nothing is sent anywhere. Both phones need the same version of Glass. Questions you have added or edited are left out.")
            }
            .padding(.horizontal, Metrics.tileGap)
            .padding(.vertical, Metrics.tileGap)
            .padding(.bottom, 20)
        }
        .appCanvas()
        .bluePage("Same exam as a friend")
    }

    // MARK: Make

    @ViewBuilder
    private var make: some View {
        PageSection {
            HStack {
                Text("Exam").font(.appBodyMedium).foregroundStyle(Palette.textPrimary)
                Spacer()
                AppMenuPicker("Exam", selection: $track, options: ExamCode.tracks) { $0.shortName }
            }
            .frame(minHeight: 60)
            RowLine()
            VStack(alignment: .leading, spacing: 10) {
                Text("Questions").font(.appBodyMedium).foregroundStyle(Palette.textPrimary)
                HStack(spacing: 6) {
                    ForEach(ExamCode.lengths, id: \.self) { length in
                        PickChip(title: "\(length)", selected: questionCount == length) { questionCount = length }
                            .accessibilityLabel("\(length) questions")
                    }
                }
            }
            .padding(.vertical, 14)
        }
        .onChange(of: track) { _ in made = nil }
        .onChange(of: questionCount) { _ in made = nil }

        if let made, let code = made.config.code {
            PageSection(title: "Your code") {
                VStack(alignment: .leading, spacing: 14) {
                    Text(code)
                        .font(.appSans(38, weight: .medium))
                        .tracking(1)
                        .foregroundStyle(Palette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .accessibilityLabel(code.map { $0 == "-" ? "," : String($0) }.joined(separator: " "))
                    Text(summary(made))
                        .font(.appCallout)
                        .foregroundStyle(Palette.textSecondary)
                    AdaptiveStack(horizontalSpacing: 8, verticalSpacing: 8) {
                        SecondaryButton(title: copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc") {
                            UIPasteboard.general.string = code
                            copied = true
                        }
                        ShareLink(item: "Take the same cluster exam as me in Glass. The code is \(code).") {
                            SharePill(title: "Send")
                        }
                        .buttonStyle(PressableButtonStyle(haptic: true))
                    }
                    PrimaryButton(title: "Start exam") { onStart(made) }
                }
                .padding(.top, 2)
                .padding(.bottom, 16)
            }
            .transition(.opacity)
        } else {
            PrimaryButton(title: "Make a code") {
                copied = false
                withAnimation(reduceMotion ? nil : Motion.gentle) {
                    made = store.mocks.makeSharedExam(track: track, questionCount: questionCount)
                }
                if made == nil {
                    problem = "This phone doesn't have enough built-in questions for that exam."
                } else {
                    problem = nil
                }
            }
            if let problem { problemText(problem) }
        }
    }

    // MARK: Enter

    @ViewBuilder
    private var enter: some View {
        PageSection(title: "Your friend's code") {
            VStack(alignment: .leading, spacing: 12) {
                TextField("For example 7KQM-42XD", text: $typed)
                    .font(.appSans(24, weight: .medium))
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .focused($typing)
                    .onSubmit(check)
                    .onChange(of: typed) { _ in
                        found = nil
                        problem = nil
                    }
                    .fieldPlate()
                if let problem { problemText(problem) }
                if let found {
                    Text(summary(found))
                        .font(.appCallout)
                        .foregroundStyle(Palette.textSecondary)
                    PrimaryButton(title: "Start exam") { onStart(found) }
                } else {
                    PrimaryButton(title: "Find exam", action: check)
                        .disabled(typed.filter { $0.isLetter || $0.isNumber }.count < 8)
                }
            }
            .padding(.top, 2)
            .padding(.bottom, 16)
        }
    }

    private func check() {
        typing = false
        switch store.mocks.sharedExam(from: typed) {
        case .success(let payload):
            withAnimation(reduceMotion ? nil : Motion.gentle) { found = payload }
            problem = nil
        case .failure(let reason):
            Haptics.warning()
            problem = reason.message
            UIAccessibility.post(notification: .announcement, argument: reason.message)
        }
    }

    private func problemText(_ text: String) -> some View {
        Text(text)
            .font(.appFootnote)
            .foregroundStyle(Palette.danger)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func summary(_ payload: MockExamPayload) -> String {
        "\(payload.config.track.displayName), \(payload.config.questionCount) questions in \(payload.config.timeLimitMinutes) minutes."
    }
}
