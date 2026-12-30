//
//  IntroLogoView.swift
//  LCVI DECA Study App
//
//  The Logo launch intro, which every new install starts with. The award rises
//  off its base in the middle of the screen, and the cut runs down it and turns
//  its band blue. Then it moves left, and the name comes out beside it as it
//  goes. It stops on the audio's peak.
//

import SwiftUI

// MARK: - Timing

/// Every beat in seconds from the start, so a frame depends on nothing but
/// the time and the Shop can draw any one of them.
private enum LogoMotion {
    static let base = (from: 0.08, length: 0.40)
    static let slab = (from: 0.36, length: 0.64)
    static let cut = (from: 0.98, length: 0.54)
    static let move = (from: 1.62, length: 0.78)
    /// The intro audio peaks here, and the award stops on it.
    static let peak = 2.40
    static let glint = (from: 2.44, length: 0.72)

    /// 0 to 1 across a beat.
    static func part(_ t: Double, _ from: Double, _ length: Double) -> Double {
        min(max((t - from) / length, 0), 1)
    }

    /// Slow at both ends.
    static func smooth(_ u: Double) -> Double { u * u * (3 - 2 * u) }

    /// Slower still at both ends, for the move.
    static func glide(_ u: Double) -> Double { u * u * u * (u * (u * 6 - 15) + 10) }

    /// Comes up just past its place and settles, with no speed left at the end.
    static func land(_ u: Double) -> Double {
        let c = 1.1, v = u - 1
        return 1 + (c + 1) * v * v * v + c * v * v
    }
}

// MARK: - Mark

/// The award, then the award beside the name, at any moment of the intro.
struct LogoMark: View {
    var time: Double

    /// Nothing moves after this.
    static let end = LogoMotion.glint.from + LogoMotion.glint.length

    var body: some View {
        Canvas { context, size in
            // Everything is measured against the award's height beside the
            // name, in the proportions of `GlassWordmark`.
            let award = AwardOutline.box, word = LetterOutline.box
            let awardWidth = award.width / award.height
            let gap = 0.169, wordHeight = 0.782
            let across = awardWidth + gap + wordHeight * word.width / word.height
            let height = min(size.width * 0.98 / across, size.height * 0.9)
            // Alone it is up to 2.1 times as tall.
            let large = min(size.height * 0.9 / height, size.width * 0.9 / (awardWidth * height), 2.1)

            let move = LogoMotion.glide(LogoMotion.part(time, LogoMotion.move.from, LogoMotion.move.length))
            let shrink = large + (1 - large) * move
            // One small push as the cut closes.
            let push = LogoMotion.part(time, LogoMotion.cut.from + LogoMotion.cut.length * 0.55, 0.42)
            let tall = height * shrink * (1 + 0.05 * pow(sin(.pi * push), 2))
            let middle = CGPoint(x: size.width / 2 - (across - awardWidth) * height / 2 * move,
                                 y: size.height / 2)

            context.drawLayer { layer in
                if move > 0 {
                    // The name keeps its place beside the award. What shows of
                    // it opens to the right as far as the award has gone left.
                    let left = middle.x + (awardWidth / 2 + gap) * tall
                    let soft = height * 0.5
                    let edge = size.width / 2 + awardWidth * tall / 2 * (1 - move)
                        + (across * height / 2 + soft) * move
                    layer.drawLayer { name in
                        var letters = name
                        let scale = wordHeight * tall / word.height
                        letters.translateBy(x: left, y: middle.y)
                        letters.scaleBy(x: scale, y: scale)
                        letters.translateBy(x: -word.minX, y: -word.midY)
                        letters.fill(LetterOutline.word, with: .color(.white))
                        guard move < 1 else { return }
                        name.blendMode = .destinationOut
                        name.fill(Path(CGRect(x: edge - soft, y: 0, width: size.width * 3, height: size.height)),
                                  with: .linearGradient(Gradient(colors: [.black.opacity(0), .black]),
                                                        startPoint: CGPoint(x: edge - soft, y: 0),
                                                        endPoint: CGPoint(x: edge, y: 0)))
                    }
                }

                var piece = layer
                piece.translateBy(x: middle.x, y: middle.y)
                piece.scaleBy(x: tall / award.height, y: tall / award.height)
                piece.translateBy(x: -award.midX, y: -award.midY)
                drawAward(in: piece)

                drawGlint(in: layer, size: size)
            }
        }
        .accessibilityHidden(true)
    }

    private func drawAward(in context: GraphicsContext) {
        let box = AwardOutline.box
        let open = LogoMotion.smooth(LogoMotion.part(time, LogoMotion.base.from, LogoMotion.base.length))
        if open > 0 {
            let grow = CGAffineTransform(translationX: box.midX, y: 0)
                .scaledBy(x: open, y: 1)
                .translatedBy(x: -box.midX, y: 0)
            context.fill(AwardOutline.base.applying(grow), with: .color(.white))
        }

        let rise = LogoMotion.part(time, LogoMotion.slab.from, LogoMotion.slab.length)
        guard rise > 0 else { return }
        var slab = context
        // Cut off just inside the base it rises out of, so no line shows where
        // the two meet.
        slab.clip(to: Path(CGRect(x: box.minX - 50, y: box.minY - 300, width: box.width + 100,
                                  height: AwardOutline.baseTop - box.minY + 304)))
        slab.translateBy(x: 0, y: (1 - LogoMotion.land(rise)) * 660)

        let cut = LogoMotion.smooth(LogoMotion.part(time, LogoMotion.cut.from, LogoMotion.cut.length))
        guard cut < 1 else {
            slab.fill(AwardOutline.slab, with: .color(.white))
            slab.fill(AwardOutline.band, with: .color(Palette.heroQuiet))
            return
        }
        slab.drawLayer { layer in
            layer.fill(AwardOutline.glass, with: .color(.white))
            guard cut > 0 else { return }
            // The cut runs down the sweep, and the band takes its colour behind it.
            layer.clip(to: Path(CGRect(x: box.minX - 50, y: box.minY - 50, width: box.width + 100,
                                       height: 50 + (AwardOutline.baseTop - box.minY) * cut)))
            layer.fill(AwardOutline.band, with: .color(Palette.heroQuiet))
            layer.blendMode = .destinationOut
            layer.fill(AwardOutline.gap, with: .color(.black))
        }
    }

    /// A band of light that crosses the finished logo once. It is blue, because
    /// white light does not show on white.
    private func drawGlint(in context: GraphicsContext, size: CGSize) {
        let u = LogoMotion.part(time, LogoMotion.glint.from, LogoMotion.glint.length)
        guard u > 0, u < 1 else { return }
        var light = context
        light.blendMode = .sourceAtop
        let band = size.width * 0.2
        let x = -band + (size.width + band * 2) * LogoMotion.smooth(u)
        light.translateBy(x: x, y: size.height / 2)
        light.rotate(by: .degrees(18))
        light.fill(Path(CGRect(x: -band / 2, y: -size.height, width: band, height: size.height * 2)),
                   with: .linearGradient(Gradient(colors: [Palette.heroQuiet.opacity(0), Palette.heroQuiet,
                                                           Palette.heroQuiet.opacity(0)]),
                                         startPoint: CGPoint(x: -band / 2, y: 0),
                                         endPoint: CGPoint(x: band / 2, y: 0)))
    }
}

/// Runs a `LogoMark` from `start`. With no start it draws `still`.
struct LogoClock: View {
    var start: Date?
    var still: Double = LogoMark.end

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: start == nil)) { timeline in
            LogoMark(time: min(start.map { timeline.date.timeIntervalSince($0) } ?? still, LogoMark.end))
        }
    }
}

// MARK: - Intro

struct IntroLogoView: View {
    var onFinish: () -> Void

    @Environment(\.glassReduceMotion) private var reduceMotion

    @State private var backdrop: Double = 0
    @State private var drift = false
    @State private var start: Date?
    @State private var markOpacity: Double = 1
    @State private var leaving = false
    @State private var finished = false
    @State private var sequence: Task<Void, Error>?

    var body: some View {
        ZStack {
            IntroBackdrop(opacity: backdrop, drift: drift)
            // Before the clock starts there is nothing to see.
            LogoClock(start: start, still: reduceMotion ? LogoMark.end : 0)
                .frame(maxWidth: 340)
                .frame(height: 200)
                .padding(.horizontal, 28)
                .scaleEffect(leaving ? 1.05 : 1)
                .opacity(leaving ? 0 : markOpacity)
        }
        .contentShape(Rectangle())
        .onTapGesture { finish(skipped: true) }
        .onAppear(perform: run)
        .onDisappear { sequence?.cancel() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Glass")
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Double tap to skip")
        .accessibilityAction { finish(skipped: true) }
    }

    private func run() {
        guard sequence == nil else { return }
        SoundEffects.intro()

        guard !reduceMotion else {
            markOpacity = 0
            withAnimation(.easeOut(duration: 0.5)) { backdrop = 1; markOpacity = 1 }
            sequence = Task { @MainActor in
                try await sleep(2.6)
                finish()
            }
            return
        }

        sequence = Task { @MainActor in
            withAnimation(.easeOut(duration: 0.6)) { backdrop = 1 }
            drift = true
            start = Date()

            // The slab lands on its base.
            let landed = LogoMotion.slab.from + LogoMotion.slab.length * 0.6
            try await sleep(landed)
            Haptics.impact(.soft, intensity: 0.6)

            // The award stops, with the whole name out.
            try await sleep(LogoMotion.peak - landed)
            Haptics.impact(.medium, intensity: 0.8)

            try await sleep(1.5)
            finish()
        }
    }

    private func sleep(_ seconds: Double) async throws {
        try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }

    private func finish(skipped: Bool = false) {
        guard !finished else { return }
        finished = true
        sequence?.cancel()
        // Let the audio finish after a normal reveal; fade it when the user skips.
        if skipped {
            SoundEffects.stop(.intro, fadeDuration: reduceMotion ? 0.2 : 0.45)
        }

        guard !reduceMotion else { onFinish(); return }
        withAnimation(.easeIn(duration: 0.45)) { leaving = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45, execute: onFinish)
    }
}

// MARK: - Shop preview

/// The Logo intro at card size, on the same clock as the launch screen.
struct LogoReveal: View {
    let playToken: Int

    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var start: Date?
    @State private var run: Task<Void, Never>?

    var body: some View {
        LogoClock(start: start)
            .frame(height: 150)
            .padding(.horizontal, 18)
            .onAppear { play() }
            .onChange(of: playToken) { _ in play() }
            .onDisappear { run?.cancel(); run = nil; start = nil }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("The Glass logo rising in the middle, then moving left as the name appears beside it")
    }

    private func play() {
        run?.cancel()
        guard !reduceMotion else { start = nil; return }
        start = Date()
        // Stop redrawing once nothing moves.
        run = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(LogoMark.end * 1_000_000_000))
            guard !Task.isCancelled else { return }
            start = nil
        }
    }
}
