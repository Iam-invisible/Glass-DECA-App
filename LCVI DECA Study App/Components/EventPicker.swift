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
        VStack(alignment: .leading, spacing: 12) {
            if let event = confirmed {
                confirmedCard(event)
            } else {
                entryField
                if !suggestions.isEmpty {
                    VStack(spacing: 6) {
                        ForEach(suggestions) { suggestion in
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
                        .font(.appCaption)
                        Button {
                            Haptics.select()
                            onSwitchCluster?(wrong.cluster)
                            confirm(wrong.code, allowingCluster: wrong.cluster)
                        } label: {
                            Text("Switch to \(wrong.cluster.shortName) and use \(wrong.code)")
                                .font(.appCaption.weight(.semibold))
                                .foregroundStyle(Palette.accent)
                        }
                        .buttonStyle(.plain)
                    }
                    .transition(.opacity)
                } else if rejected && suggestions.isEmpty {
                    Label(rejectionLine,
                          systemImage: "exclamationmark.triangle")
                        .font(.appCaption)
                        .foregroundStyle(Palette.danger)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.opacity)
                }

                Button {
                    Haptics.tap()
                    eventCode = ""
                    typed = ""
                    rejected = false
                    focused = false
                } label: {
                    Text("I haven't decided yet")
                        .font(.appFootnote.weight(.medium))
                        .foregroundStyle(Palette.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                                .fill(Palette.cardSunken)
                        )
                }
                .buttonStyle(.plain)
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
                .font(.appCallout)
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
                    Image(systemName: "arrow.right.circle.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(Palette.accent)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Confirm event code")
            }
        }
        .padding(.horizontal, 13)
        .frame(minHeight: 50)
        .background(
            RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                .fill(Palette.cardSunken)
        )
        // An outline here means the field is refusing what was typed. At
        // rest the sunken fill is the whole control.
        .overlay {
            if rejected {
                RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                    .strokeBorder(Palette.danger, lineWidth: 2)
            }
        }
    }

    private func suggestionRow(_ event: DECAEvent) -> some View {
        Button {
            confirm(event.code)
        } label: {
            HStack(spacing: 11) {
                Text(event.code)
                    .font(.appCaptionBold)
                    .foregroundStyle(Palette.accent)
                    .frame(minWidth: 44, alignment: .leading)
                Text(event.name)
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 9)
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Palette.cardSunken.opacity(0.7))
            )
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
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 9) {
                Text(event.code)
                    .font(.appCaptionBold)
                    .foregroundStyle(Palette.canvas)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(event.cluster.tint))
                Text(event.name)
                    .font(.appCallout.weight(.medium))
                    .foregroundStyle(Palette.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }

            Text(event.formatSummary)
                .font(.appFootnote)
                .foregroundStyle(Palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            FlowRow(spacing: 7) {
                if event.hasAnyExam {
                    componentChip("Exam", "doc.text.fill", Palette.accent)
                }
                if event.hasAnyRoleplay {
                    componentChip("Roleplay", "person.wave.2.fill", Palette.emphasis)
                }
                if event.hasAnyWrittenSubmission {
                    componentChip("Written", "doc.text.fill", Palette.emphasis)
                }
                if event.hasAnyPresentation {
                    componentChip("Presentation", "person.and.background.dotted", Palette.success)
                }
            }

            Button {
                Haptics.tap()
                eventCode = ""
                typed = ""
            } label: {
                Text("Change event")
                    .font(.appCaption.weight(.semibold))
                    .foregroundStyle(Palette.accent)
            }
            .buttonStyle(.plain)
            .padding(.top, 1)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                .fill(Palette.card)
                .shadow(color: Palette.shadow.opacity(0.06), radius: 16, y: 6)
        )
        .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.97)))
    }

    /// The icon keeps the tint and the word takes the ink: a chip filled from
    /// its own colour cannot also use it for text (§8.62).
    private func componentChip(_ text: String, _ symbol: String, _ tint: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
                .foregroundStyle(tint)
                .decorative()
            Text(text)
                .foregroundStyle(Palette.textPrimary)
        }
            .font(.appCaption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(tint.opacity(0.14)))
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
