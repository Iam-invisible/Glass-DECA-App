//
//  EventPicker.swift
//  LCVI DECA Study App
//
//  Event-code picker with catalogue validation and type-ahead suggestions.
//  Cluster tracks show matching events; combined exams show the full catalogue.
//

import SwiftUI

struct EventPicker: View {
    /// The confirmed code, or "" for undecided.
    @Binding var eventCode: String
    /// The cluster the student has already chosen. Only its events are
    /// offered, and codes from other clusters are refused. Nil for either
    /// cross-cluster exam, which offers the whole Ontario catalogue.
    let cluster: DECACluster?
    /// Called after selection so the event's exam type can update the study track.
    var onSelectEvent: ((DECAEvent) -> Void)? = nil
    /// Offered when a typed code is real but belongs elsewhere, so the
    /// student can move clusters deliberately instead of being stuck.
    var onSwitchCluster: ((DECACluster) -> Void)? = nil

    @State private var typed = ""
    @State private var rejected = false
    /// A valid code from the wrong cluster; held so the refusal can name it.
    @State private var mismatch: DECAEvent? = nil
    @FocusState private var focused: Bool
    @Environment(\.glassReduceMotion) private var reduceMotion

    /// Scoped to the student's cluster: the picker never offers an event
    /// they cannot enter.
    private var suggestions: [DECAEvent] {
        DECAEvents.suggestions(for: typed, cluster: cluster)
    }
    private var confirmed: DECAEvent? { DECAEvents.event(forCode: eventCode) }

    /// Includes the chosen cluster when the picker is cluster-scoped.
    private var rejectionLine: String {
        guard let cluster else {
            return "That isn't an event code. Check the spelling, or tap I haven't decided yet."
        }
        return "That isn't a \(cluster.shortName) event code. Check the spelling, or tap I haven't decided yet."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Metrics.tileGap) {
            if let event = confirmed {
                confirmedCard(event)
            } else {
                entryField
                if !suggestions.isEmpty {
                    PageSection {
                        ForEach(Array(suggestions.enumerated()), id: \.element.id) { index, suggestion in
                            if index > 0 { RowLine() }
                            suggestionRow(suggestion)
                        }
                    }
                    .transition(.opacity)
                }
                // Both bindings are required rather than only `mismatch`:
                // `confirm` never sets a mismatch when there is no cluster to
                // be mismatched against, so this cannot render without one.
                if let wrong = mismatch, let chosen = cluster {
                    VStack(alignment: .leading, spacing: 8) {
                        // The triangle carries the colour and the words take
                        // the ink; emphasis text is under 4.5:1 in dark mode.
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Image(systemName: "exclamationmark.triangle")
                                .foregroundStyle(Palette.emphasis)
                                .decorative()
                            Text("\(wrong.code) belongs to \(wrong.cluster.shortName), but you chose \(chosen.shortName).")
                                .foregroundStyle(Palette.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .font(.appFootnote)
                        Button {
                            Haptics.select()
                            onSwitchCluster?(wrong.cluster)
                            confirm(wrong.code, allowingCluster: wrong.cluster)
                        } label: {
                            Text("Switch to \(wrong.cluster.shortName) and use \(wrong.code)")
                                .font(.appCallout.weight(.medium))
                                .foregroundStyle(Palette.accent)
                                .hitTarget()
                        }
                        .buttonStyle(.plain)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .appCard()
                    .transition(.opacity)
                } else if rejected && suggestions.isEmpty {
                    Label(rejectionLine,
                          systemImage: "exclamationmark.triangle")
                        .font(.appFootnote)
                        .foregroundStyle(Palette.danger)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 6)
                        .transition(.opacity)
                }

                SecondaryButton(title: "I haven't decided yet") {
                    eventCode = ""
                    typed = ""
                    rejected = false
                    focused = false
                }
                .padding(.top, 4)
            }
        }
        .animation(reduceMotion ? nil : Motion.snappy, value: suggestions.count)
        .animation(reduceMotion ? nil : Motion.snappy, value: eventCode)
        .animation(reduceMotion ? nil : Motion.quick, value: rejected)
        .animation(reduceMotion ? nil : Motion.quick, value: mismatch)
        // A cluster change can strand a previously valid code. Widening to
        // the combined exam strands nothing; every code is valid there.
        .onChange(of: cluster) { newCluster in
            guard let newCluster else { return }
            if let current = DECAEvents.event(forCode: eventCode), current.cluster != newCluster {
                eventCode = ""
            }
        }
    }

    // MARK: Entry

    private var entryField: some View {
        HStack(spacing: 10) {
            TextField("Event code, such as EIP, PMK or HTDM", text: $typed)
                .font(.appBodyMedium)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .focused($focused)
                .submitLabel(.done)
                .onSubmit { confirm(typed) }
                .onChange(of: typed) { _ in rejected = false; mismatch = nil }

            if !typed.isEmpty {
                Button {
                    confirm(typed)
                } label: {
                    Image(systemName: "arrow.right")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Palette.canvas)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(Palette.textPrimary))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Confirm event code")
            }
        }
        .padding(.leading, 22)
        .padding(.trailing, 8)
        .frame(minHeight: 60)
        .background(Capsule(style: .continuous).fill(Palette.card))
        // An outline here means the field is refusing what was typed.
        .overlay {
            if rejected {
                Capsule(style: .continuous).strokeBorder(Palette.danger, lineWidth: 2)
            }
        }
    }

    private func suggestionRow(_ event: DECAEvent) -> some View {
        Button {
            confirm(event.code)
        } label: {
            HStack(spacing: 12) {
                Text(event.code)
                    .font(.appBodyMedium)
                    .foregroundStyle(Palette.textPrimary)
                    .frame(minWidth: 62, alignment: .leading)
                Text(event.name)
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Palette.textTertiary)
                    .decorative()
            }
            .padding(.vertical, 10)
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(event.code), \(event.name)")
    }

    // MARK: Confirmed

    /// Once an event is known the card states what the season actually looks
    /// like, including when the two levels differ, which is the whole reason
    /// the catalogue models them separately.
    private func confirmedCard(_ event: DECAEvent) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(event.code)
                    .font(.appSans(44, weight: .medium))
                    .tracking(-1.6)
                    .foregroundStyle(Palette.textPrimary)
                Text(event.name)
                    .font(.appBodyMedium)
                    .foregroundStyle(Palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)

            Text(event.formatSummary)
                .font(.appCallout)
                .foregroundStyle(Palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            FlowRow(spacing: 6) {
                if event.hasAnyExam { TagPill(text: "Exam", color: Palette.textPrimary, icon: "doc.text") }
                if event.hasAnyRoleplay { TagPill(text: "Roleplay", color: Palette.textPrimary, icon: "person.wave.2") }
                if event.hasAnyWrittenSubmission { TagPill(text: "Written", color: Palette.textPrimary, icon: "square.and.pencil") }
                if event.hasAnyPresentation { TagPill(text: "Presentation", color: Palette.textPrimary, icon: "person.and.background.dotted") }
            }

            SecondaryButton(title: "Change event") {
                eventCode = ""
                typed = ""
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard(padding: 20)
        .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.97)))
    }

    // MARK: Validation

    private func confirm(_ raw: String, allowingCluster override: DECACluster? = nil) {
        guard let event = DECAEvents.event(forCode: raw) else {
            Haptics.error()
            rejected = true
            mismatch = nil
            return
        }
        // Real code, wrong cluster: name it rather than silently reassigning.
        // With no cluster in play there is no wrong cluster to be in, so this
        // falls straight through to the accept path below.
        if let scope = override ?? cluster, event.cluster != scope {
            Haptics.warning()
            rejected = false
            mismatch = event
            return
        }
        Haptics.success()
        focused = false
        eventCode = event.code
        onSelectEvent?(event)
        typed = ""
        rejected = false
        mismatch = nil
    }
}

// MARK: - Keeping an event across a track change

extension DECAEvent {
    /// Whether this event still makes sense once the student picks `track`.
    /// A cluster keeps its own events, and a combined exam keeps the events
    /// that lead to it, which is `ClusterQuiz.outcome`'s rule. The cluster
    /// and track pickers are separate screens from this one, so they clear
    /// the event themselves rather than relying on `onChange(of: cluster)`.
    func belongs(to track: StudyTrack) -> Bool {
        if let cluster = track.selectionCluster { return self.cluster == cluster }
        return recommendedStudyTrack == track
    }
}
