//
//  ExamCards.swift
//  LCVI DECA Study App
//
//  The exam left part way through, the pace of a finished one, and the score
//  a student can send a friend who sat the same paper.
//

import SwiftUI

// MARK: - Part way through

struct ExamDraftCard: View {
    let draft: ExamDraft
    let onResume: () -> Void
    let onDiscard: () -> Void
    @State private var confirming = false

    var body: some View {
        PageSection(title: "Exam in progress", note: note) {
            VStack(alignment: .leading, spacing: 14) {
                SegmentBar(total: min(draft.items.count, 50),
                           done: Int((Double(min(draft.items.count, 50)) * share).rounded(.down)),
                           lit: Palette.meterLit, unlit: Palette.cardSunken, height: 10)
                    .decorative()
                Text(detail)
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                AdaptiveStack(horizontalSpacing: 8, verticalSpacing: 8) {
                    AXGate { isAX in
                        SecondaryButton(title: "Delete") { confirming = true }
                            .frame(width: isAX ? nil : 104)
                    }
                    PrimaryButton(title: "Resume exam", minHeight: 54, action: onResume)
                }
            }
            .padding(.top, 6)
            .padding(.bottom, 16)
        }
        .confirmationDialog("Delete this exam?", isPresented: $confirming, titleVisibility: .visible) {
            Button("Delete exam", role: .destructive, action: onDiscard)
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Its \(draft.answeredCount) answer\(draft.answeredCount == 1 ? "" : "s") won't be marked.")
        }
    }

    private var share: Double { Double(draft.answeredCount) / Double(max(1, draft.items.count)) }

    private var note: String? {
        draft.secondsLeft.map { "\(max(1, Int(($0 / 60).rounded()))) min left" }
    }

    private var detail: String {
        let track = StudyTrack.from(draft.track)?.shortName ?? "Cluster exam"
        return "\(track). \(draft.answeredCount) of \(draft.items.count) answered, saved \(draft.savedAt.formatted(.relative(presentation: .named)))."
    }
}

// MARK: - Pace

struct PacingCard: View {
    let pacing: ExamPacing

    private var top: Double { max(pacing.blocks.map(\.average).max() ?? 1, (pacing.even ?? 0) * 1.25, 1) }

    var body: some View {
        PageSection(title: "Your pace", note: "\(ExamPacing.spoken(pacing.average)) each") {
            VStack(alignment: .leading, spacing: 14) {
                chart
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(pacing.notes, id: \.self) { note in
                        Text(note)
                            .font(.appCallout)
                            .foregroundStyle(Palette.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Your pace")
        .accessibilityValue("\(ExamPacing.spoken(pacing.average)) a question on average. "
                            + (pacing.even.map { "An even pace is \(ExamPacing.spoken($0)). " } ?? "")
                            + pacing.notes.joined(separator: " "))
    }

    /// One bar for each tenth of the paper, against the even pace.
    private var chart: some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { geo in
                ZStack(alignment: .bottomLeading) {
                    HStack(alignment: .bottom, spacing: 5) {
                        ForEach(pacing.blocks) { block in
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(Palette.meterLit)
                                .frame(height: max(4, geo.size.height * block.average / top))
                                .frame(maxWidth: .infinity)
                        }
                    }
                    if let even = pacing.even {
                        Rectangle()
                            .fill(Palette.textPrimary)
                            .frame(height: 1.5)
                            .offset(y: -geo.size.height * even / top)
                    }
                }
            }
            .frame(height: 96)
            HStack {
                Text("Question \(pacing.blocks.first?.first ?? 1)")
                Spacer(minLength: 8)
                if let even = pacing.even {
                    HStack(spacing: 6) {
                        Rectangle().fill(Palette.textPrimary).frame(width: 14, height: 1.5)
                        Text("Even pace, \(Int(even.rounded())) s")
                    }
                    Spacer(minLength: 8)
                }
                Text("\(pacing.blocks.last?.last ?? 1)")
            }
            .font(.appFootnote)
            .monospacedDigit()
            .foregroundStyle(Palette.textSecondary)
            .axLineLimit(1)
            .axScale(0.7)
        }
    }
}

// MARK: - Sharing a score

struct FriendResult: Equatable {
    let score: Int
    let correct: Int
    let total: Int
    let track: String
    let code: String

    init(summary: MockExamSummary, code: String) {
        score = Int(summary.scorePercent.rounded())
        correct = summary.correctCount
        total = summary.questionCount
        track = summary.track.shortName
        self.code = code
    }
}

struct FriendResultCard: View {
    let result: FriendResult
    @State private var image: Image?

    var body: some View {
        PageSection(title: "Compare with a friend", note: result.code) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Send your score as a picture. Your friend can enter the code on it to take the same exam.")
                    .font(.appCallout)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let image {
                    ShareLink(item: image, preview: SharePreview("My Glass exam score", image: image)) {
                        SharePill(title: "Share my score")
                    }
                    .buttonStyle(PressableButtonStyle(haptic: true))
                }
            }
            .padding(.top, 2)
            .padding(.bottom, 16)
        }
        .onAppear { if image == nil { image = FriendScorePicture(result: result).rendered() } }
    }
}

/// The face of a share button, matching `SecondaryButton`.
struct SharePill: View {
    let title: String
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "square.and.arrow.up").font(.system(size: 15, weight: .semibold)).decorative()
            Text(title).font(.appCallout.weight(.medium))
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 54)
        .foregroundStyle(Palette.textPrimary)
        .background(Capsule(style: .continuous).fill(Palette.cardSunken))
        .contentShape(Capsule())
    }
}

/// The picture itself: the score, the paper and its code. No name on it, since
/// Glass does not know one.
struct FriendScorePicture: View {
    let result: FriendResult

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 9) {
                GlassLogo(height: 32)
                GlassLettering(height: 25)
                Spacer()
                Text(result.track).font(.appSans(15, weight: .medium)).opacity(0.85)
            }
            Spacer()
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text("\(result.score)").font(.appSans(116, weight: .medium)).tracking(-5)
                Text("%").font(.appSans(56, weight: .medium)).opacity(0.7)
            }
            Text("\(result.correct) of \(result.total) right on a practice cluster exam")
                .font(.appSans(15, weight: .medium)).opacity(0.85)
            Spacer()
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Take the same exam").font(.appSans(13, weight: .medium)).opacity(0.85)
                    Text(result.code).font(.appSans(27, weight: .semibold)).tracking(1.5)
                }
                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 13)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.white.opacity(0.16)))
            Text("Sample practice questions. Not affiliated with DECA Inc. or DECA Ontario.")
                .font(.appSans(9.5, weight: .regular)).opacity(0.8)
                .padding(.top, 12)
        }
        .foregroundStyle(.white)
        .padding(26)
        .frame(width: 360, height: 420)
        .background(Palette.heroGradient)
        // A picture is one size for everyone who opens it.
        .dynamicTypeSize(.large)
    }

    @MainActor func rendered() -> Image? {
        let renderer = ImageRenderer(content: self)
        renderer.scale = 3
        renderer.isOpaque = true
        return renderer.uiImage.map(Image.init(uiImage:))
    }
}
