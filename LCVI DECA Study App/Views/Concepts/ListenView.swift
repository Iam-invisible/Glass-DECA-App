//
//  ListenView.swift
//  LCVI DECA Study App
//
//  The player for concepts read aloud. The page being read is on the screen
//  as well, with the part being spoken in full ink.
//

import SwiftUI

/// What to play. A new value each time, so the same list can be opened twice.
struct ListenPayload: Identifiable {
    let id = UUID()
    let concepts: [Concept]
}

struct ListenView: View {
    let concepts: [Concept]

    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.glassReduceMotion) private var reduceMotion
    @StateObject private var listener = ConceptListener()

    var body: some View {
        ScrollViewReader { reader in
            ScrollView {
                VStack(spacing: Metrics.tileGap) {
                    hero
                    PageSection {
                        ForEach(Array(listener.parts.enumerated()), id: \.offset) { index, part in
                            if index > 0 { RowLine() }
                            row(part, at: index).id(index)
                        }
                    }
                    .padding(.horizontal, Metrics.tileGap)
                    PageNote("Your phone reads these pages itself, so this works offline. You can lock the screen and keep listening.")
                        .padding(.horizontal, Metrics.tileGap)
                }
                .padding(.bottom, 20)
            }
            .onChange(of: listener.part) { part in
                withAnimation(reduceMotion ? nil : Motion.gentle) {
                    reader.scrollTo(part, anchor: UnitPoint(x: 0.5, y: 0.35))
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { controls }
        .appCanvas()
        .statusInk(overBlue: true)
        .onAppear {
            listener.onHeard = { store.settings.conceptSeenAt[$0.id] = Date().timeIntervalSince1970 }
            listener.open(concepts, pace: store.settings.listenPace)
        }
        .onDisappear { listener.close() }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                HeroLabel(listener.isFinished
                          ? "Finished"
                          : concepts.count == 1 ? "Concept" : "Concept \(listener.index + 1) of \(concepts.count)")
                Spacer()
                RoundButton(symbol: "xmark", label: "Stop and close", ink: .white, fill: .white.opacity(0.16)) { dismiss() }
            }
            Text(listener.concept?.term ?? "")
                .font(.appLargeTitle)
                .tracking(-0.8)
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
            SegmentBar(total: max(1, listener.parts.count),
                       done: listener.isFinished ? listener.parts.count : listener.part)
        }
        .padding(.horizontal, 24)
        .blueHero(bottom: 26)
    }

    private func row(_ part: SpokenPart, at index: Int) -> some View {
        let on = index == listener.part && !listener.isFinished
        return Button {
            Haptics.select()
            listener.go(to: listener.index, part: index)
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                Text(part.title)
                    .font(.appFootnote.weight(.medium))
                    .foregroundStyle(on ? Palette.accent : Palette.textSecondary)
                Text(part.text)
                    .font(.appCallout)
                    .foregroundStyle(on ? Palette.textPrimary : Palette.textSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Reads from here")
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }

    private var controls: some View {
        FootBar {
            VStack(spacing: 14) {
                HStack(spacing: 6) {
                    ForEach(ListenPace.allCases) { pace in
                        PickChip(title: pace.title, selected: listener.pace == pace) {
                            listener.pace = pace
                            store.settings.listenPace = pace
                        }
                    }
                }
                HStack(spacing: 28) {
                    side("backward.end.fill", "Back", enabled: true) { listener.previous() }
                    Button {
                        Haptics.tap()
                        listener.toggle()
                    } label: {
                        Image(systemName: listener.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 26, weight: .semibold))
                            .foregroundStyle(Palette.canvas)
                            .frame(width: 72, height: 72)
                            .background(Circle().fill(Palette.textPrimary))
                    }
                    .buttonStyle(PressableButtonStyle(scale: 0.94, haptic: false))
                    .accessibilityLabel(listener.isPlaying ? "Pause" : listener.isFinished ? "Play again" : "Play")
                    side("forward.end.fill", "Next concept", enabled: listener.index + 1 < concepts.count) { listener.next() }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func side(_ symbol: String, _ label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(enabled ? Palette.textPrimary : Palette.textTertiary)
                .frame(width: 54, height: 54)
                .background(Circle().fill(Palette.card))
        }
        .buttonStyle(PressableButtonStyle(haptic: false))
        .disabled(!enabled)
        .accessibilityLabel(label)
    }
}
