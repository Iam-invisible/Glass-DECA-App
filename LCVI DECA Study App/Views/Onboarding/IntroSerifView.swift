//
//  IntroSerifView.swift
//  LCVI DECA Study App
//
//  The Serif launch reveal, set in the interface's own display face. A rule
//  draws along the baseline, the letters rise out of it one at a time, and the
//  rule then runs into the end of the word and becomes the full stop.
//
//  Deliberately unlike the other two: nothing is traced or written, and
//  nothing fills as glass. It is printed ink on the page, like a title card.
//

import SwiftUI

// MARK: - Mark

/// "Glass." at any stage of the Serif reveal. Shared by the launch intro, the
/// Shop's preview and the Shop row, so the three cannot drift apart.
///
/// `Animatable` so the body re-evaluates every frame while `rise` and `line`
/// interpolate (§8.10). Without it SwiftUI would tween each letter's final
/// offset directly, and every letter would move at once with no stagger.
struct SerifMark: View, Animatable {
    /// 0...1 across the whole word; each letter takes its own slice of it.
    var rise: Double
    /// 0...1 draws the rule left to right, 1...2 retracts it into the stop.
    var line: Double
    /// Scale of the full stop, animated by the caller with a spring.
    var dot: CGFloat
    var ink: Color = Palette.textPrimary
    var stop: Color = Palette.accent

    static let word = WordGlyphs.make("Glass.", fontName: AppType.display, size: 260)

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(rise, line) }
        set { rise = newValue.first; line = newValue.second }
    }

    private var word: WordGlyphs { Self.word }
    /// Every glyph but the last; the last is the full stop.
    private var letterCount: Int { max(0, word.glyphs.count - 1) }
    /// How much of the rise each letter spends moving. Overlapping slices read
    /// as one motion passing along the word rather than five separate ones.
    private let span = 0.5

    var body: some View {
        GeometryReader { geo in
            let rect = CGRect(origin: .zero, size: geo.size)
            let t = word.transform(into: rect)
            let letters = word.glyphs.prefix(letterCount)
                .reduce(CGRect.null) { $0.union($1.boundingBox) }
                .applying(t)
            let stopBox = (word.glyphs.last?.boundingBox ?? .zero).applying(t)
            let inkHeight = max(1, letters.height)
            // The letters rise out of the line they sit on, so it is also
            // where they are cut off.
            let floor = letters.maxY

            ZStack(alignment: .topLeading) {
                ZStack {
                    ForEach(0..<letterCount, id: \.self) { index in
                        letter(index, inkHeight: inkHeight)
                    }
                }
                .mask(alignment: .top) {
                    // Open past the frame upward and to both sides, so an
                    // overshooting or still-spread letter is only ever cut
                    // by the line it is rising out of.
                    Rectangle()
                        .frame(width: rect.width + inkHeight * 2, height: floor + inkHeight)
                        .offset(y: -inkHeight)
                }

                rule(from: letters.minX, to: stopBox.midX, y: floor, inkHeight: inkHeight)

                TracedGlyph(word: word, index: word.glyphs.count - 1, trimEnd: 1)
                    .fill(stop)
                    .scaleEffect(dot, anchor: UnitPoint(x: stopBox.midX / max(1, rect.width),
                                                        y: stopBox.midY / max(1, rect.height)))
                    .opacity(dot > 0.01 ? 1 : 0)
            }
        }
        .accessibilityHidden(true)
    }

    private func letter(_ index: Int, inkHeight: CGFloat) -> some View {
        let e = CGFloat(eased(local(index)))
        let settled = min(e, 1)
        let centre = CGFloat(letterCount - 1) / 2
        return TracedGlyph(word: word, index: index, trimEnd: 1)
            .fill(ink)
            .blur(radius: (1 - settled) * inkHeight * 0.10)
            // Starts spread out and closes up as it lands: the word's tracking
            // tightens as it rises.
            .offset(x: (CGFloat(index) - centre) * inkHeight * 0.10 * (1 - settled),
                    y: (1 - e) * inkHeight * 1.05)
            .opacity(min(1, local(index) * 2.5))
    }

    /// The rule as a capsule between two moving ends. It fades once it is
    /// shorter than it is thick, which is the moment the stop takes over.
    private func rule(from start: CGFloat, to end: CGFloat, y: CGFloat, inkHeight: CGFloat) -> some View {
        let weight = max(1, inkHeight * 0.022)
        let head = start + (end - start) * CGFloat(min(line, 1))
        let tail = start + (end - start) * CGFloat(max(line - 1, 0))
        let length = max(0, head - tail)
        return Capsule()
            .fill(ink.opacity(0.55))
            .frame(width: max(weight, length), height: weight)
            .offset(x: tail, y: y + weight * 0.6)
            .opacity(line <= 0 ? 0 : min(1, Double(length / (weight * 3))))
    }

    private func local(_ index: Int) -> Double {
        guard letterCount > 1 else { return rise }
        let step = (1 - span) / Double(letterCount - 1)
        return min(max((rise - Double(index) * step) / span, 0), 1)
    }

    /// Ease-out with a small overshoot: a letter comes up just past its place
    /// and settles. Zero slope at the end, so the landing has no corner
    /// (§8.58); the start's corner happens below the line, out of sight.
    private func eased(_ u: Double) -> Double {
        let c1 = 1.1, c3 = c1 + 1
        let v = u - 1
        return 1 + c3 * v * v * v + c1 * v * v
    }
}

// MARK: - Intro

struct IntroSerifView: View {
    var onFinish: () -> Void

    @Environment(\.glassReduceMotion) private var reduceMotion

    @State private var backdrop: Double = 0
    @State private var rise: Double = 0
    @State private var line: Double = 0
    @State private var dot: CGFloat = 0
    @State private var scale: CGFloat = 0.96
    @State private var markOpacity: Double = 1
    @State private var drift = false
    @State private var leaving = false
    @State private var finished = false
    @State private var sequence: Task<Void, Never>?

    var body: some View {
        ZStack {
            IntroBackdrop(opacity: backdrop, drift: drift)
            SerifMark(rise: rise, line: line, dot: dot)
                .frame(height: 104)
                .padding(.horizontal, 60)
                .scaleEffect(scale)
                .opacity(markOpacity)
        }
        .opacity(leaving ? 0 : 1)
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

    // MARK: Choreography

    private func run() {
        guard sequence == nil else { return }
        SoundEffects.intro()

        guard !reduceMotion else {
            rise = 1; line = 2; dot = 1; scale = 1; markOpacity = 0
            withAnimation(.easeOut(duration: 0.5)) { backdrop = 1; markOpacity = 1 }
            sequence = Task { @MainActor in
                try? await sleep(2.8)
                finish()
            }
            return
        }

        sequence = Task { @MainActor in
            withAnimation(.easeOut(duration: 0.6)) { backdrop = 1 }
            drift = true
            // A slow push-in under the whole sequence, the way a title card
            // is shot.
            withAnimation(.easeOut(duration: 3.2)) { scale = 1 }

            try? await sleep(0.25)
            withAnimation(.timingCurve(0.65, 0, 0.35, 1, duration: 0.75)) { line = 1 }

            // The letters follow the rule out from the left. Linear, because
            // each letter eases its own slice.
            try? await sleep(0.25)
            withAnimation(.linear(duration: 1.5)) { rise = 1 }

            // The rule runs into the end of the word, accelerating, and
            // arrives on the audio's peak.
            try? await sleep(1.5)
            withAnimation(.timingCurve(0.55, 0, 0.9, 0.55, duration: 0.35)) { line = 2 }

            try? await sleep(0.35)
            Haptics.impact(.medium, intensity: 0.8)
            // A single small thing landing, which is what `bubble` is for.
            withAnimation(Motion.bubble) { dot = 1 }

            try? await sleep(2.0)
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
        withAnimation(.easeIn(duration: 0.45)) {
            leaving = true
            scale = 1.05
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45, execute: onFinish)
    }
}
