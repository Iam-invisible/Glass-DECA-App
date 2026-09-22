//
//  CompetitionStrip.swift
//  LCVI DECA Study App
//
//  Shows the selected event and its scored components. Without an event, it
//  shows the current study track and a prompt to choose one.
//

import SwiftUI

struct CompetitionStrip: View {
    let event: DECAEvent?
    let track: StudyTrack
    /// Opens the event picker when supplied.
    var action: (() -> Void)? = nil

    /// VoiceOver uses the event name instead of spelling the code.
    private var spoken: String {
        guard let event else {
            return "Your track: \(track.displayName). No event chosen yet."
        }
        return "Your event: \(event.name). \(event.formatSummary)"
    }

    private var code: String { (event?.code ?? track.code).uppercased() }

    private var name: String { event?.name ?? track.displayName }

    /// One-line summary of the event format.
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
                    // Give the event code the heading face.
                    Text(code)
                        .font(.appTileTitle)
                        .foregroundStyle(Palette.textPrimary)
                        .lineLimit(1)

                    Text(name)
                        .font(.appCaption)
                        .foregroundStyle(Palette.textSecondary)
                        .lineLimit(1)
                        .axScale(0.75)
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
