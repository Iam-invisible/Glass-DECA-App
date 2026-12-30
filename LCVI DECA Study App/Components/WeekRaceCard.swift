//
//  WeekRaceCard.swift
//  LCVI DECA Study App
//
//  This week's right answers against last week's.
//

import SwiftUI

struct WeekRaceCard: View {
    let race: WeekRace

    var body: some View {
        PageSection(title: "Beat last week", note: race.timeLeft) {
            VStack(alignment: .leading, spacing: 14) {
                bar("This week", race.thisWeek, lit: Palette.meterLit)
                if race.lastWeek > 0 { bar("Last week", race.lastWeek, lit: Palette.strokeStrong) }
                Text(race.line)
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 6)
            .padding(.bottom, 14)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Beat last week. \(race.timeLeft)")
        .accessibilityValue("\(race.thisWeek) right this week, \(race.lastWeek) last week. \(race.line)")
    }

    private func bar(_ title: String, _ value: Int, lit: Color) -> some View {
        let top = CGFloat(max(1, race.thisWeek, race.lastWeek))
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.appBodyMedium).foregroundStyle(Palette.textPrimary)
                Spacer(minLength: 8)
                Text("\(value.formatted()) right")
                    .font(.appCallout)
                    .monospacedDigit()
                    .foregroundStyle(Palette.textSecondary)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Palette.cardSunken)
                    Capsule().fill(lit)
                        .frame(width: max(10, geo.size.width * CGFloat(value) / top))
                        .opacity(value == 0 ? 0 : 1)
                }
            }
            .frame(height: 10)
        }
    }
}
