//
//  IntroPreview.swift
//  LCVI DECA Study App
//
//  Animated shop previews built from the same wordmark primitives as the full
//  intros, with fewer effects for small sizes and older devices.
//

import SwiftUI

// MARK: - Still mark

/// Static mark for a shop row, in the state each intro leaves it: the award
/// for Logo, outlined for Etched, filled for Script, set with its full stop for Serif,
/// and dripping for Liquid.
struct IntroMark: View {
    let style: IntroStyle
    var side: CGFloat = 46

    var body: some View {
        ZStack {
            switch style {
            case .logo:
                // Beside its name the award would be 9pt tall here.
                GlassLogo(height: side * 0.7)
            case .script:
                WordShape(word: .glassScript)
                    .fill(.white)
            case .classic:
                WordShape(word: .glass)
                    .stroke(.white, style: StrokeStyle(lineWidth: 1.1,
                                                               lineCap: .round,
                                                               lineJoin: .round))
            case .serif:
                SerifMark(rise: 1, line: 2, dot: 1)
            case .liquid:
                // Out of the pool with drips hanging and its reflection under it:
                // without those it would look like Script's filled word.
                PoolMark(time: PoolMark.rest, widthFraction: 0.96)
            }
        }
        // The award has its own height; the rest are one line of type.
        .padding(.horizontal, side * (style == .logo ? 0 : 0.14))
        .padding(.vertical, side * (style == .logo ? 0 : 0.30))
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }
}

// MARK: - Playing reveal

/// The intro's reveal, at card size.
///
/// Runs on appear and again whenever `playToken` changes, so the card can offer
/// a replay without this view owning a button.
struct IntroReveal: View {
    let isScript: Bool
    let playToken: Int

    @Environment(\.glassReduceMotion) private var reduceMotion

    @State private var write: CGFloat = 0
    @State private var fill: Double = 0
    @State private var bloom: Double = 0
    @State private var inkFade: Double = 1
    @State private var sweep: CGFloat = -1.4
    @State private var run: Task<Void, Never>?

    private var word: WordGlyphs { isScript ? .glassScript : .glass }

    /// The glass gradient both intros pour into the letters.
    private var glass: LinearGradient {
        LinearGradient(colors: [.white, Palette.heroText, Palette.heroQuiet],
                       startPoint: .top, endPoint: .bottom)
    }

    var body: some View {
        GeometryReader { geo in
            let rect = CGRect(origin: .zero, size: geo.size)
            let ink = word.fittedInkHeight(in: rect)
            let inflate = ink * 0.020
            let reveal = ink * 0.095

            ZStack {
                solid(glass, inflate: inflate)
                    .blur(radius: 9)
                    .opacity(0.5 * bloom)

                if isScript {
                    // Only where the nib has already been. Same mask the real
                    // script intro uses, at the same proportion of ink height.
                    solid(glass, inflate: inflate)
                        .mask(
                            PenStroke(word: word, progress: write)
                                .stroke(style: StrokeStyle(lineWidth: reveal,
                                                           lineCap: .round,
                                                           lineJoin: .round))
                        )
                        .opacity(inkFade)
                } else {
                    // The hairline being etched, letter after letter.
                    ForEach(word.glyphs.indices, id: \.self) { index in
                        TracedGlyph(word: word, index: index, trimEnd: letterTrim(index))
                            .stroke(
                                LinearGradient(colors: [.white, Palette.heroQuiet],
                                               startPoint: .topLeading,
                                               endPoint: .bottomTrailing),
                                style: StrokeStyle(lineWidth: 1.3, lineCap: .round, lineJoin: .round)
                            )
                            .opacity(inkFade)
                    }
                }

                solid(glass, inflate: inflate)
                    .opacity(fill)

                // Position the sweep in a full-size container before masking it.
                GeometryReader { sweepBox in
                    LinearGradient(colors: [.clear, .white.opacity(0.85), .clear],
                                   startPoint: .leading, endPoint: .trailing)
                        .frame(width: sweepBox.size.width * 0.4)
                        .offset(x: sweep * sweepBox.size.width)
                        .blur(radius: 4)
                }
                .mask(solid(Color.black, inflate: inflate))
                .opacity(fill)
                .allowsHitTesting(false)
            }
        }
        .frame(height: 92)
        .padding(.horizontal, 26)
        .onAppear { start() }
        .onChange(of: playToken) { _ in start() }
        .onDisappear { run?.cancel(); run = nil }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isScript ? "The word glass, written by hand and filled"
                                     : "The word Glass, traced and filled")
    }

    /// The letterform as a swollen body rather than a hollow outline: filled,
    /// plus a round-joined stroke of the same style to puff the silhouette out.
    private func solid<S: ShapeStyle>(_ style: S, inflate: CGFloat) -> some View {
        ZStack {
            WordShape(word: word).fill(style)
            WordShape(word: word)
                .stroke(style, style: StrokeStyle(lineWidth: inflate,
                                                  lineCap: .round, lineJoin: .round))
        }
    }

    /// Word-level progress into a per-letter trim, so the etch runs in sequence
    /// rather than every letter at once. Only the classic reveal uses it.
    private func letterTrim(_ index: Int) -> CGFloat {
        guard word.glyphs.count > 1 else { return write }
        let span = 0.42
        let step = (1.0 - span) / Double(word.glyphs.count - 1)
        let local = (Double(write) - Double(index) * step) / span
        return CGFloat(min(max(local, 0), 1))
    }

    /// Replays the intro's choreography at a shorter preview duration.
    private func start() {
        run?.cancel()

        guard !reduceMotion else {
            write = 1; fill = 1; bloom = 1; inkFade = 0; sweep = 1.4
            return
        }

        write = 0; fill = 0; bloom = 0; inkFade = 1; sweep = -1.4

        run = Task { @MainActor in
            withAnimation(isScript ? .timingCurve(0.40, 0, 0.40, 1, duration: 1.40)
                                   : .timingCurve(0.35, 0, 0.25, 1, duration: 1.32)) {
                write = 1
            }
            try? await Task.sleep(nanoseconds: UInt64(1.34 * 1_000_000_000))
            guard !Task.isCancelled else { return }

            withAnimation(.spring(response: 0.65, dampingFraction: 0.72)) {
                fill = 1
                bloom = 1
            }
            // The etched hairline stays faintly visible under the glass, the
            // way it does at full size; the script's ink hands over completely,
            // because by then it is the same shape as the fill behind it.
            withAnimation(.easeOut(duration: isScript ? 0.5 : 0.9)) {
                inkFade = isScript ? 0 : 0.45
            }

            try? await Task.sleep(nanoseconds: UInt64(0.22 * 1_000_000_000))
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 1.0)) { sweep = 1.4 }
        }
    }
}

// MARK: - Serif reveal

/// The Serif intro at card size: the same `SerifMark` the launch screen draws,
/// on a shorter clock.
struct SerifReveal: View {
    let playToken: Int

    @Environment(\.glassReduceMotion) private var reduceMotion

    @State private var rise: Double = 0
    @State private var line: Double = 0
    @State private var dot: CGFloat = 0
    @State private var run: Task<Void, Never>?

    var body: some View {
        SerifMark(rise: rise, line: line, dot: dot)
            .frame(height: 92)
            .padding(.horizontal, 26)
            .onAppear { start() }
            .onChange(of: playToken) { _ in start() }
            .onDisappear { run?.cancel(); run = nil }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("The word Glass rising out of a line, which becomes its full stop")
    }

    private func start() {
        run?.cancel()

        guard !reduceMotion else {
            rise = 1; line = 2; dot = 1
            return
        }

        rise = 0; line = 0; dot = 0

        run = Task { @MainActor in
            withAnimation(.timingCurve(0.65, 0, 0.35, 1, duration: 0.55)) { line = 1 }
            try? await Task.sleep(nanoseconds: UInt64(0.18 * 1_000_000_000))
            guard !Task.isCancelled else { return }
            withAnimation(.linear(duration: 1.1)) { rise = 1 }

            try? await Task.sleep(nanoseconds: UInt64(1.1 * 1_000_000_000))
            guard !Task.isCancelled else { return }
            withAnimation(.timingCurve(0.55, 0, 0.9, 0.55, duration: 0.3)) { line = 2 }

            try? await Task.sleep(nanoseconds: UInt64(0.3 * 1_000_000_000))
            guard !Task.isCancelled else { return }
            withAnimation(Motion.bubble) { dot = 1 }
        }
    }
}
