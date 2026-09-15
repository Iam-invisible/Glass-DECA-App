//
//  CompetitionStrip.swift
//  LCVI DECA Study App
//
//  What the student is competing in, and what that competition will score.
//
//  This was `EventTag` — a cluster glyph and a code, 11pt, one line. It said
//  the true thing and almost none of the useful one. The catalogue models
//  `regional` and `provincial` components *separately* for every one of the 50
//  events, precisely so the app can tell a student that their event advances
//  out of regionals on a cluster exam and does not present until provincials —
//  and until now the only screen that ever showed it was the event picker,
//  which a student sees once during onboarding and then never again.
//
//  So the tag becomes a credential. A DECA competitor spends the day wearing a
//  badge with their event on it; this is the app's version of that object, and
//  it is the reason it is a filled strip rather than loose text. It reads as a
//  thing you were issued, which is what makes the home screen feel like it
//  belongs to a competition rather than to a revision app.
//
//  Undecided is a first-class answer (§6), so it falls back to the track and
//  says plainly what picking an event would buy, rather than showing an empty
//  slot or inventing a format for an event that has not been chosen. The track
//  rather than the cluster, because a combined-exam student has no one cluster
//  to fall back to and the strip would otherwise name a category they did not
//  choose.
//

import SwiftUI

struct CompetitionStrip: View {
    let event: DECAEvent?
    let track: StudyTrack
    /// Routes to the event picker. The strip is the one place on the home
    /// screen that names the event, so it is the obvious place to change it.
    var action: (() -> Void)? = nil

    /// What VoiceOver says. The code is an initialism and would otherwise be
    /// spelled out letter by letter, which tells a student nothing they did
    /// not know from the screen they are on.
    private var spoken: String {
        guard let event else {
            return "Your track: \(track.displayName). No event chosen yet."
        }
        return "Your event: \(event.name). \(event.formatSummary)"
    }

    private var code: String { (event?.code ?? track.code).uppercased() }

    private var name: String { event?.name ?? track.displayName }

    /// The season in one line. `formatSummary` already collapses the two
    /// levels when they match, which is most events — repeating an identical
    /// component list twice is what makes a strip look like a form.
    private var format: String {
        event?.formatSummary ?? "Choose your event to see what it scores."
    }

    var body: some View {
        Group {
            if let action {
                Button {
                    Haptics.tap()
                    action()
                } label: { strip }
                .buttonStyle(PressableButtonStyle(scale: 0.99, haptic: false))
            } else {
                strip
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityAddTraits(action == nil ? [] : .isButton)
    }

    private var strip: some View {
        HStack(spacing: 13) {
            ClusterPlate(systemImage: track.symbol, tone: .steel, size: 40)

            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    // The code is set in the display serif at the tile size.
                    // It is the one string a competitor says out loud, and
                    // giving it the heading face is what separates it from the
                    // caption under it without a second colour.
                    Text(code)
                        .font(.appTileTitle)
                        .foregroundStyle(Palette.textPrimary)
                        .lineLimit(1)

                    Text(name)
                        .font(.appCaption)
                        .foregroundStyle(Palette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }

                Text(format)
                    .font(.appCaption)
                    .foregroundStyle(Palette.textTertiary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)

            if action != nil {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Palette.textTertiary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Palette.cardSunken)
        )
        .metalRim(cornerRadius: 20, strength: 0.14)
    }
}
