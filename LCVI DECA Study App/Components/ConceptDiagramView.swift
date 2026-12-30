//
//  ConceptDiagramView.swift
//  LCVI DECA Study App
//
//  Draws a concept page's diagram (Models/Concept.swift). A chart goes through
//  `QuestionFigureView`, the same renderer the bank's questions use, so the two
//  cannot drift; the other four kinds are built from shapes and text here. All
//  of it follows the theme and both schemes, and none of it is an image.
//
//  Nothing here draws a box of its own round the picture: a diagram always sits
//  on a white card, and its blocks are the deck's pale tone or the cobalt of
//  the page's blue.
//
//  VoiceOver reads one element per diagram: its title, then its summary, which
//  the author writes to carry everything the picture shows.
//
//  `glance` is the feed card's version: the same picture drawn larger, with
//  the notes and the caption left off, so the shape carries the idea and the
//  full page keeps every word. It is a scale, 0 for the page and 1 or more on
//  a feed card, which tries the largest that fits. The pieces read it from
//  the environment.
//
//  `play` builds a feed card's diagram piece by piece when the card lands:
//  steps pop down their numbers and draw the line between them, a curve or a
//  chart wipes across, a pyramid stacks up from its base, a split's columns
//  slide in from their own sides, and an equation's answer lands last with a
//  bounce. The page always draws it finished (`.still`), and so does Reduce
//  Motion.
//
//  Once built, three kinds keep moving, and only where the motion is the idea:
//  a light runs along the product life cycle because the curve is time passing,
//  a marker travels down a timeline for the same reason, and a light goes
//  round a cycle's steps because a cycle starts again. Everything else holds
//  still once built: a light crossing a matrix or a pulse through an equation
//  was tried and taught nothing. One `TimelineView` drives it (`LiveClock`),
//  paused unless the card is on screen, so the page and every other card cost
//  nothing. The live motion sits in modifiers of its own, outside the
//  build-in's, so a frame of it never cancels a piece still arriving (§8.69).
//

import SwiftUI

/// How a diagram arrives. `.still` draws it finished; `.waiting` holds every
/// piece back (a feed card mounted beside the one on screen); `.playing`
/// builds it.
enum DiagramPlay: Equatable {
    case still, waiting, playing
}

struct ConceptDiagramView: View {
    let diagram: ConceptDiagram
    var glance: CGFloat = 0
    var play: DiagramPlay = .still
    /// Drops the title and a matrix's notes and closes the rows up, for a
    /// card with no room for them.
    var brief = false

    /// When this diagram first started playing; the live motion's clock runs
    /// from here.
    @State private var playedAt: Date?

    var body: some View {
        // Always the same `TimelineView`, paused unless playing, rather than
        // one only while playing: swapping the root would rebuild every piece
        // and a card swiped back to would lose its built picture.
        TimelineView(.animation(minimumInterval: nil, paused: play != .playing || playedAt == nil)) { timeline in
            drawing
                .environment(\.conceptDiagramTime,
                             play == .playing ? playedAt.map { timeline.date.timeIntervalSince($0) } : nil)
        }
        .onAppear { if play == .playing, playedAt == nil { playedAt = Date() } }
        .onChange(of: play) { now in
            if now == .playing, playedAt == nil { playedAt = Date() }
        }
    }

    private var drawing: some View {
        VStack(alignment: .leading, spacing: 12) {
            if diagram.kind != .chart, !brief {
                Text(diagram.title)
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .diagramPiece(0, .rise)
            }
            content
                .environment(\.conceptDiagramScale, glance)
                .environment(\.conceptDiagramBrief, brief)
            if glance == 0, let caption = diagram.caption, !caption.isEmpty {
                Text(caption)
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .environment(\.conceptDiagramPlay, play)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(diagram.title)
        .accessibilityValue(diagram.summary)
    }

    @ViewBuilder
    private var content: some View {
        switch diagram.kind {
        case .chart:
            if let figure = diagram.figure {
                QuestionFigureView(figure: figure, chartHeight: glance > 0 ? 190 * glance : 190)
                    .diagramPiece(1, .wipe)
            }
        case .matrix:
            MatrixDiagram(cells: diagram.cells ?? [], xLabel: diagram.xLabel, yLabel: diagram.yLabel)
        case .stages:
            if diagram.shape == .curve {
                CurveStages(stages: diagram.stages ?? [])
            } else {
                StepStages(stages: diagram.stages ?? [], cycles: diagram.shape == .cycle)
            }
        case .pyramid:
            PyramidDiagram(levels: diagram.levels ?? [])
        case .split:
            if let left = diagram.left, let right = diagram.right {
                SplitDiagram(left: left, right: right)
            }
        case .equation:
            EquationDiagram(parts: diagram.parts ?? [], ops: diagram.ops ?? [])
        case .timeline:
            TimelineDiagram(points: diagram.points ?? [])
        }
    }
}

private struct ConceptDiagramScaleKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

private struct ConceptDiagramBriefKey: EnvironmentKey {
    static let defaultValue = false
}

private struct ConceptDiagramPlayKey: EnvironmentKey {
    static let defaultValue = DiagramPlay.still
}

private struct ConceptDiagramTimeKey: EnvironmentKey {
    static let defaultValue: Double? = nil
}

private extension EnvironmentValues {
    /// 0 on the page; on a feed card, how much larger to draw the glance.
    var conceptDiagramScale: CGFloat {
        get { self[ConceptDiagramScaleKey.self] }
        set { self[ConceptDiagramScaleKey.self] = newValue }
    }

    var conceptDiagramBrief: Bool {
        get { self[ConceptDiagramBriefKey.self] }
        set { self[ConceptDiagramBriefKey.self] = newValue }
    }

    var conceptDiagramPlay: DiagramPlay {
        get { self[ConceptDiagramPlayKey.self] }
        set { self[ConceptDiagramPlayKey.self] = newValue }
    }

    /// Seconds since the diagram started playing, or nil where it is still:
    /// the page, Reduce Motion, and every card not on screen.
    var conceptDiagramTime: Double? {
        get { self[ConceptDiagramTimeKey.self] }
        set { self[ConceptDiagramTimeKey.self] = newValue }
    }
}

// MARK: - Living motion

/// The motion a diagram keeps up once it has built: a light travelling
/// through its pieces in reading order. Nil until the build has finished, and
/// always nil where the diagram is still.
private struct LiveClock {
    /// Seconds since the build finished.
    let t: Double
    /// Eases the motion in over half a second, so it starts rather than snaps.
    let strength: Double

    /// Starts once the piece built at `order` has landed.
    init?(_ time: Double?, after order: Int) {
        guard let time else { return nil }
        let start = DiagramPiece.lead + DiagramPiece.beat * Double(order) + 0.45
        guard time > start else { return nil }
        t = time - start
        let s = min(1, t / 0.5)
        strength = s * s * (3 - 2 * s)
    }

    /// Where the light is, in pieces: 0 on the first, `count` back round to
    /// it. `hold` keeps it on the last piece a while before it goes round.
    func position(count: Int, period: Double, hold: Double = 0) -> Double {
        let n = Double(max(count, 1))
        let raw = t.truncatingRemainder(dividingBy: n * period + hold) / period
        // Held, it rests on the last piece before going round; otherwise it
        // runs on from the last piece back to the first.
        return hold > 0 ? min(n - 1, raw) : raw
    }

    /// How lit piece `i` is: 1 with the light on it, falling smoothly to 0 a
    /// whole piece away. With `wraps`, the light leaving the last piece is
    /// already reaching the first.
    func glow(_ i: Int, count: Int, period: Double, hold: Double = 0, wraps: Bool = true) -> Double {
        let p = position(count: count, period: period, hold: hold)
        var d = abs(p - Double(i))
        if wraps { d = min(d, Double(max(count, 1)) - d) }
        let x = max(0, 1 - d)
        return x * x * (3 - 2 * x) * strength
    }
}

// MARK: - Building in

/// How one piece of a diagram arrives.
private enum Entrance {
    /// Grows out of itself with an overshoot: a number, a cell, a block.
    case pop
    /// Floats up into place: a title, a level, a label.
    case rise
    case fromLeading, fromTrailing
    /// Grows down from its top edge: the line joining two steps.
    case drawDown
    /// Uncovered left to right: a curve or a chart, as if drawn.
    case wipe
    /// Drops in from larger and settles with a bounce: an equation's result.
    case slam
}

private extension View {
    /// Holds this piece back until the diagram plays, then brings it in after
    /// `order` beats. Nothing happens on the page, where the diagram is still.
    func diagramPiece(_ order: Int, _ entrance: Entrance = .pop) -> some View {
        modifier(DiagramPiece(order: order, entrance: entrance))
    }
}

private struct DiagramPiece: ViewModifier {
    let order: Int
    let entrance: Entrance
    @Environment(\.conceptDiagramPlay) private var play
    @State private var arrived = false

    /// Pieces arrive a tenth of a second apart, after a short settle so the
    /// card has finished sliding in first.
    static let beat = 0.1
    static let lead = 0.18

    func body(content: Content) -> some View {
        let on = play == .still || arrived
        Group {
            if entrance == .wipe {
                content.mask(alignment: .leading) {
                    Rectangle().scaleEffect(x: on ? 1 : 0.001, y: 1, anchor: .leading)
                }
            } else {
                content
                    .opacity(on ? 1 : 0)
                    .scaleEffect(x: on ? 1 : startScale.x, y: on ? 1 : startScale.y, anchor: anchor)
                    .offset(x: on ? 0 : startOffset.width, y: on ? 0 : startOffset.height)
            }
        }
        .onAppear { if play == .playing { arrive() } }
        .onChange(of: play) { now in
            if now == .playing { arrive() }
        }
    }

    private var startScale: (x: CGFloat, y: CGFloat) {
        switch entrance {
        case .pop: return (0.6, 0.6)
        case .slam: return (1.35, 1.35)
        case .drawDown: return (1, 0.001)
        case .rise, .fromLeading, .fromTrailing, .wipe: return (0.96, 0.96)
        }
    }

    private var startOffset: CGSize {
        switch entrance {
        case .rise: return CGSize(width: 0, height: 18)
        case .fromLeading: return CGSize(width: -26, height: 0)
        case .fromTrailing: return CGSize(width: 26, height: 0)
        default: return .zero
        }
    }

    private var anchor: UnitPoint { entrance == .drawDown ? .top : .center }

    private var animation: Animation {
        switch entrance {
        case .wipe: return .easeInOut(duration: 0.9)
        case .drawDown: return .easeOut(duration: 0.3)
        case .slam: return Motion.bouncy
        default: return Motion.pop
        }
    }

    /// Once only: a card swiped away and back keeps its finished picture.
    private func arrive() {
        guard !arrived else { return }
        withAnimation(animation.delay(Self.lead + Self.beat * Double(order))) { arrived = true }
    }
}

// MARK: - Shared looks

/// The two fills a diagram's blocks take: a pale tone of the deck, and the
/// cobalt of the page's own blue for the part the picture is about.
private struct BlockFill: View {
    var cobalt = false
    var radius: CGFloat = 20

    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(cobalt ? AnyShapeStyle(Palette.cobaltGradient) : AnyShapeStyle(Palette.deckTones[0]))
    }
}

// MARK: - Matrix

private struct MatrixDiagram: View {
    let cells: [ConceptDiagram.Item]
    let xLabel: String?
    let yLabel: String?
    @Environment(\.conceptDiagramScale) private var scale
    @Environment(\.conceptDiagramBrief) private var brief
    private var glance: Bool { scale > 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let rows = rowNames {
                // Each row's name sits over that row. Drawn as axis titles,
                // the second one landed right-aligned under the grid, where
                // it read as a stray caption rather than as the bottom row's
                // name.
                axis(rows.top).diagramPiece(1, .rise)
                Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                    GridRow { cell(0); cell(1) }
                }
                axis(rows.bottom).padding(.top, 6).diagramPiece(4, .rise)
                Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                    GridRow { cell(2); cell(3) }
                }
            } else {
                if let yLabel { axis(yLabel).diagramPiece(1, .rise) }
                Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                    GridRow { cell(0); cell(1) }
                    GridRow { cell(2); cell(3) }
                }
                if let xLabel {
                    axis(xLabel).frame(maxWidth: .infinity, alignment: .trailing)
                        .diagramPiece(7, .rise)
                }
            }
        }
    }

    /// Three matrices (marketing mix, packaging, segmentation) have no axes:
    /// their labels name the two rows, written "Top: …" and "Bottom: …". The
    /// others describe real axes ("Left helps, right hurts") and keep the
    /// axis layout.
    private var rowNames: (top: String, bottom: String)? {
        guard let yLabel, let xLabel,
              yLabel.hasPrefix("Top:"), xLabel.hasPrefix("Bottom:") else { return nil }
        func name(_ text: Substring) -> String {
            let trimmed = text.trimmingCharacters(in: .whitespaces)
            return trimmed.prefix(1).uppercased() + trimmed.dropFirst()
        }
        return (name(yLabel.dropFirst(4)), name(xLabel.dropFirst(7)))
    }

    private func axis(_ text: String) -> some View {
        Text(text)
            .font(.appFootnote)
            .foregroundStyle(Palette.textSecondary)
    }

    @ViewBuilder
    private func cell(_ index: Int) -> some View {
        if cells.indices.contains(index) {
            let item = cells[index]
            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.appSans(glance ? 18 * scale : 17, weight: .medium))
                    .tracking(-0.3)
                    .foregroundStyle(Palette.textPrimary)
                if !brief, let note = item.note {
                    Text(note)
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textPrimary.opacity(0.78))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            // On a feed card a cell is as tall as its words, matched across
            // its row; a fixed minimum left the short cells half empty.
            .frame(maxWidth: .infinity, minHeight: brief ? 56 : (glance ? 74 : 84),
                   maxHeight: glance ? .infinity : nil, alignment: .topLeading)
            .background(BlockFill())
            // Reading order, so the grid fills the way it is read.
            .diagramPiece(2 + index + (index >= 2 ? 1 : 0), .pop)
        }
    }
}

// MARK: - Stages

/// A rise and fall, divided into stages: the product life cycle's shape, drawn
/// as the same thin bars as the days on You.
private struct CurveStages: View {
    let stages: [ConceptDiagram.Item]
    @Environment(\.conceptDiagramScale) private var scale
    @Environment(\.conceptDiagramTime) private var time
    private var glance: Bool { scale > 0 }

    /// A light rides the curve, start to finish, and lifts the name of the
    /// stage it is passing through.
    private var live: LiveClock? { LiveClock(time, after: 2 + stages.count * 2) }
    private static let ride = 3.2

    /// Smooth hump: slow start, steep rise, a plateau, then decline.
    private static func height(_ t: Double) -> Double {
        let rise = 1 / (1 + exp(-11 * (t - 0.32)))
        let fall = 1 - 0.75 * max(0, (t - 0.72) / 0.28) * max(0, (t - 0.72) / 0.28)
        return rise * fall
    }

    /// How far along the curve the light is, 0 to 1, with a beat of rest at
    /// the end before it starts again.
    private var along: Double? {
        guard let live else { return nil }
        let u = live.t.truncatingRemainder(dividingBy: Self.ride + 0.6) / Self.ride
        return min(1, u)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Canvas { context, size in
                let width: CGFloat = 4
                let count = max(8, Int(size.width / 9))
                let step = (size.width - width) / CGFloat(count - 1)
                for i in 0..<count {
                    let t = Double(i) / Double(count - 1)
                    let h = max(width, size.height * Self.height(t))
                    let bar = Path(roundedRect: CGRect(x: CGFloat(i) * step, y: size.height - h, width: width, height: h),
                                   cornerRadius: width / 2)
                    // Before the light starts, and wherever the diagram is
                    // still, every bar is lit. Once it runs, the bars ahead
                    // of it are the quiet tone.
                    context.fill(bar, with: .color(Palette.meterLit))
                    if let along, let live, t > along {
                        context.fill(bar, with: .color(Palette.deckTones[1].opacity(live.strength)))
                    }
                }
            }
            .frame(height: glance ? 150 * scale : 120)
            .diagramPiece(1, .wipe)

            HStack(alignment: .top, spacing: 4) {
                ForEach(Array(stages.enumerated()), id: \.offset) { index, stage in
                    Text(stage.title)
                        .font(.appSans(glance ? 14 * scale : 13, weight: .medium))
                        .foregroundStyle(Palette.textPrimary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity)
                        .modifier(Lift(glow: stageGlow(index)))
                        // Each name lands as the wipe passes over its stage.
                        .diagramPiece(2 + index * 2, .rise)
                }
            }
            if !glance { StageNotes(stages: stages) }
        }
    }

    /// How lit stage `index`'s name is: 1 while the light is in that stage,
    /// easing across the boundaries.
    private func stageGlow(_ index: Int) -> Double {
        guard let along, let live, along < 1 else { return 0 }
        let p = along * Double(max(stages.count, 1)) - 0.5
        let x = max(0, 1 - abs(p - Double(index)))
        return min(1, x * 1.6) * live.strength
    }
}

/// Numbered steps down the page, joined by a line. Vertical rather than
/// across, so six steps read at any text size on a 375pt phone.
private struct StepStages: View {
    let stages: [ConceptDiagram.Item]
    let cycles: Bool
    @Environment(\.conceptDiagramScale) private var scale
    @Environment(\.conceptDiagramTime) private var time
    private var glance: Bool { scale > 0 }

    /// A cycle keeps going round: each step glows in turn and a light runs
    /// down the line to the next, because the point of a cycle is that it
    /// starts again. A plain list of steps holds still once built; its
    /// numbers already say the order.
    private var live: LiveClock? { cycles ? LiveClock(time, after: 1 + stages.count * 2) : nil }
    private static let period = 0.95

    private func glow(_ index: Int) -> Double {
        live?.glow(index, count: stages.count, period: Self.period) ?? 0
    }

    /// Where along the line under step `index` the travelling light is, 0 to
    /// 1, or nil while it is elsewhere.
    private func travel(_ index: Int) -> Double? {
        guard let live else { return nil }
        let p = live.position(count: stages.count, period: Self.period)
        let along = p - Double(index)
        return along >= 0 && along < 1 ? along : nil
    }

    var body: some View {
        let well: CGFloat = glance ? 34 * scale : 32
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(stages.enumerated()), id: \.offset) { index, stage in
                HStack(alignment: .top, spacing: 14) {
                    VStack(spacing: 0) {
                        Text("\(index + 1)")
                            .font(.numeric(glance ? 16 * scale : 15, weight: .medium))
                            .foregroundStyle(.white)
                            .frame(width: well, height: well)
                            .background(Circle().fill(Palette.cobaltGradient))
                            .modifier(Beacon(glow: glow(index)))
                            .diagramPiece(1 + index * 2, .pop)
                        if index < stages.count - 1 {
                            Capsule()
                                .fill(Palette.deckTones[1])
                                .frame(width: 3)
                                .frame(minHeight: 8, maxHeight: .infinity)
                                .overlay(Runner(along: travel(index), strength: live?.strength ?? 0))
                                .padding(.vertical, 3)
                                .diagramPiece(2 + index * 2, .drawDown)
                        }
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(stage.title)
                            .font(.appSans(glance ? 19 * scale : 17, weight: .medium))
                            .tracking(-0.3)
                            .foregroundStyle(Palette.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        if !glance, let note = stage.note {
                            Text(note)
                                .font(.appFootnote)
                                .foregroundStyle(Palette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.top, glance ? 5 * scale : 5)
                    .padding(.bottom, index < stages.count - 1 ? (glance ? 18 * scale : 14) : 0)
                    .modifier(Lift(glow: glow(index), slide: 5))
                    .diagramPiece(1 + index * 2, .fromLeading)
                    Spacer(minLength: 0)
                }
            }
            if cycles {
                BlueChip(text: "Then it starts again", symbol: "arrow.triangle.2.circlepath",
                         ink: Palette.textPrimary, fill: Palette.deckTones[0])
                    .padding(.top, 12)
                    .diagramPiece(1 + stages.count * 2, .rise)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct StageNotes: View {
    let stages: [ConceptDiagram.Item]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(stages.enumerated()), id: \.offset) { _, stage in
                if let note = stage.note {
                    (Text(stage.title + ": ").font(.appSans(14, weight: .semibold))
                        .foregroundColor(Palette.textPrimary)
                     + Text(note).font(.appFootnote).foregroundColor(Palette.textSecondary))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

// MARK: - Pyramid

/// Levels as cards of a deck seen from the front: each one wider and paler
/// than the one above it.
private struct PyramidDiagram: View {
    let levels: [ConceptDiagram.Item]
    @Environment(\.conceptDiagramScale) private var scale
    private var glance: Bool { scale > 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(spacing: 4) {
                ForEach(Array(levels.enumerated()), id: \.offset) { index, level in
                    Text(level.title)
                        .font(.appSans(glance ? 17 * scale : 15, weight: .medium))
                        .foregroundStyle(index == 0 ? .white : Palette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 8)
                        .frame(height: glance ? 48 * scale : 42)
                        .frame(maxWidth: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(index == 0 ? AnyShapeStyle(Palette.cobaltGradient) : AnyShapeStyle(tone(index)))
                        )
                        .containerRelativeWidth(widthFraction(index))
                        // Built from the base up.
                        .diagramPiece(1 + (levels.count - 1 - index) * 2, .rise)
                }
            }
            .frame(maxWidth: .infinity)
            if !glance { StageNotes(stages: levels) }
        }
    }

    /// Darkest under the top, palest at the base.
    private func tone(_ index: Int) -> Color {
        Palette.deckTones[min(2, max(0, levels.count - 1 - index))]
    }

    /// The top level is the narrowest; each one below widens to the base.
    private func widthFraction(_ index: Int) -> CGFloat {
        let count = max(levels.count, 1)
        return 0.46 + 0.54 * CGFloat(index + 1) / CGFloat(count)
    }
}

private extension View {
    /// A fraction of the available width, centred. `containerRelativeFrame` is
    /// iOS 17, so this reads the width through a `GeometryReader` background.
    func containerRelativeWidth(_ fraction: CGFloat) -> some View {
        modifier(RelativeWidth(fraction: fraction))
    }
}

private struct RelativeWidth: ViewModifier {
    let fraction: CGFloat
    @State private var available: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .frame(width: available > 0 ? available * fraction : nil)
            .frame(maxWidth: .infinity)
            .background(GeometryReader { geo in
                Color.clear
                    .onAppear { available = geo.size.width }
                    .onChange(of: geo.size.width) { available = $0 }
            })
    }
}

// MARK: - Split

/// Two sides next to each other, one pale and one cobalt, so which side a line
/// belongs to is clear before it is read.
private struct SplitDiagram: View {
    let left: ConceptDiagram.Side
    let right: ConceptDiagram.Side
    @Environment(\.conceptDiagramScale) private var scale
    @Environment(\.conceptDiagramBrief) private var brief
    private var glance: Bool { scale > 0 }

    var body: some View {
        AdaptiveStack(horizontalSpacing: 6, verticalSpacing: 6) {
            column(left, cobalt: false, first: 1, from: .fromLeading)
            column(right, cobalt: true, first: 2, from: .fromTrailing)
        }
    }

    /// Each column slides in from its own side, then its items follow,
    /// alternating sides so the two lists fill together.
    private func column(_ side: ConceptDiagram.Side, cobalt: Bool, first: Int, from: Entrance) -> some View {
        let ink: Color = cobalt ? .white : Palette.textPrimary
        return VStack(alignment: .leading, spacing: 0) {
            Text(side.title)
                .font(.appSans(glance ? 18 * scale : 17, weight: .medium))
                .tracking(-0.3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 10)
            ForEach(Array(side.items.enumerated()), id: \.offset) { position, item in
                VStack(alignment: .leading, spacing: 0) {
                    Rectangle().fill(ink.opacity(cobalt ? 0.26 : 0.12)).frame(height: 1)
                    Text(item)
                        .font(glance ? Font.custom(AppType.regular, size: 15.5 * scale, relativeTo: .callout) : .appFootnote)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, brief ? 5 : (glance ? 9 * scale : 8))
                }
                .diagramPiece(first + 2 + position * 2, .rise)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(ink)
        .padding(.horizontal, 14)
        .padding(.top, 14)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(BlockFill(cobalt: cobalt))
        .diagramPiece(first, from)
    }
}

// MARK: - Equation

/// A formula worked down the card the way it is written out on paper: each
/// term with its figure from the page's example on the right, the operator in
/// front of the figure, and the answer large on cobalt at the foot.
///
/// It ran across the card as a row of blocks until the Deep blue redraw. Down
/// it, a term has the whole width for its name and a figure as long as
/// "$12,313.78" keeps its size.
private struct EquationDiagram: View {
    let parts: [ConceptDiagram.Part]
    let ops: [String]
    @Environment(\.conceptDiagramScale) private var scale
    @Environment(\.conceptDiagramBrief) private var brief
    private var glance: Bool { scale > 0 }

    private var hasResult: Bool { ops.last == "=" }

    /// The terms land one at a time, and the answer drops in last with a
    /// bounce, so the sum reads in order.
    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(parts.enumerated()), id: \.offset) { index, part in
                if hasResult && index == parts.count - 1 {
                    result(part)
                        .padding(.top, 8)
                        .diagramPiece(2 + index * 2, .slam)
                } else {
                    VStack(spacing: 0) {
                        if index > 0 { RowLine() }
                        term(part, op: index > 0 && index <= ops.count ? ops[index - 1] : nil)
                    }
                    .diagramPiece(1 + index * 2, .rise)
                }
            }
        }
    }

    private func term(_ part: ConceptDiagram.Part, op: String?) -> some View {
        AdaptiveStack(horizontalSpacing: 12, verticalSpacing: 2, rowAlignment: .firstTextBaseline) {
            Text(part.label)
                .font(.appSans(glance ? 17 * scale : 16))
                .foregroundStyle(Palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                if let op {
                    // The system face rather than Manrope: Manrope's ÷ has
                    // dots so small that at 20pt it reads as a +, which on an
                    // equation is a wrong sum.
                    Text(op)
                        .font(.system(size: glance ? 21 * scale : 19, weight: .medium))
                        .foregroundStyle(Palette.meterLit)
                }
                if let value = part.value {
                    Text(value)
                        .font(.appSans(glance ? 25 * scale : 22, weight: .medium))
                        .tracking(-0.8)
                        .monospacedDigit()
                        .foregroundStyle(Palette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .layoutPriority(1)
        }
        .padding(.vertical, brief ? 6 : (glance ? 12 * scale : 11))
    }

    private func result(_ part: ConceptDiagram.Part) -> some View {
        AdaptiveStack(horizontalSpacing: 12, verticalSpacing: 2) {
            Text(part.label)
                .font(.appSans(glance ? 17 * scale : 16, weight: .medium))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let value = part.value {
                let (figure, unit) = value.figureAndUnit
                TwoTone.hero(figure, unit, size: glance ? 46 * scale : 40)
                    .layoutPriority(1)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, brief ? 6 : (glance ? 14 * scale : 11))
        .background(BlockFill(cobalt: true))
    }
}

extension String {
    /// "260 bags" as 260 and bags, "75%" as 75 and %, so a figure can be set
    /// in two tones. A figure with nothing after it, or one written first
    /// ("$2,500", "US$2,000"), comes back whole.
    var figureAndUnit: (String, String) {
        if hasSuffix("%") { return (String(dropLast()), "%") }
        guard let space = firstIndex(of: " ") else { return (self, "") }
        return (String(self[..<space]), String(self[index(after: space)...]))
    }
}

// MARK: - Timeline

/// Marks along a line, with when on the left: a vesting schedule, a payback
/// period, a loan's life. Down the card, so five marks read at any size.
private struct TimelineDiagram: View {
    let points: [ConceptDiagram.Point]
    @Environment(\.conceptDiagramScale) private var scale
    @Environment(\.conceptDiagramTime) private var time
    private var glance: Bool { scale > 0 }

    /// A marker travels down the line, and each mark ripples as it arrives.
    private var live: LiveClock? { LiveClock(time, after: points.count * 2) }
    private static let period = 1.0

    private func glow(_ index: Int) -> Double {
        live?.glow(index, count: points.count, period: Self.period, hold: 0.6, wraps: false) ?? 0
    }

    private func travel(_ index: Int) -> Double? {
        guard let live else { return nil }
        let along = live.position(count: points.count, period: Self.period, hold: 0.6) - Double(index)
        return along >= 0 && along < 1 ? along : nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(points.enumerated()), id: \.offset) { index, point in
                HStack(alignment: .top, spacing: 12) {
                    Text(point.at)
                        .font(.appSans(glance ? 15 * scale : 14, weight: .medium))
                        .foregroundStyle(Palette.textSecondary)
                        .frame(width: glance ? 74 * scale : 72, alignment: .leading)
                        .padding(.top, 2)
                        .diagramPiece(1 + index * 2, .fromLeading)
                    VStack(spacing: 0) {
                        Circle()
                            .fill(Palette.meterLit)
                            .frame(width: 14, height: 14)
                            .modifier(Ripple(glow: glow(index)))
                            .padding(.top, 4)
                            .diagramPiece(1 + index * 2, .pop)
                        if index < points.count - 1 {
                            Capsule()
                                .fill(Palette.deckTones[1])
                                .frame(width: 3)
                                .frame(minHeight: 8, maxHeight: .infinity)
                                .overlay(Runner(along: travel(index), strength: live?.strength ?? 0))
                                .padding(.top, 3)
                                .diagramPiece(2 + index * 2, .drawDown)
                        }
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(point.title)
                            .font(.appSans(glance ? 18 * scale : 17, weight: .medium))
                            .tracking(-0.3)
                            .foregroundStyle(Palette.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        if !glance, let note = point.note {
                            Text(note)
                                .font(.appFootnote)
                                .foregroundStyle(Palette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.bottom, index < points.count - 1 ? (glance ? 20 * scale : 14) : 0)
                    .modifier(Lift(glow: glow(index), slide: 5))
                    .diagramPiece(1 + index * 2, .fromTrailing)
                    Spacer(minLength: 0)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Live pieces

/// A line of text the light is on: nudged forward and brought up a touch.
private struct Lift: ViewModifier {
    let glow: Double
    var slide: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .scaleEffect(1 + 0.04 * glow, anchor: .leading)
            .offset(x: slide * glow)
    }
}

/// A numbered step the light is on: it swells, glows, and a ring opens out
/// round it.
private struct Beacon: ViewModifier {
    let glow: Double

    func body(content: Content) -> some View {
        content
            .scaleEffect(1 + 0.16 * glow)
            .background(Circle()
                .stroke(Palette.meterLit.opacity(0.35 * glow), lineWidth: 5)
                .scaleEffect(1 + 0.35 * glow))
            .shadow(color: Palette.meterLit.opacity(0.55 * glow), radius: 8 * glow)
    }
}

/// A timeline mark the light reaches: it swells and a ring ripples out.
private struct Ripple: ViewModifier {
    let glow: Double

    func body(content: Content) -> some View {
        content
            .scaleEffect(1 + 0.5 * glow)
            .background(Circle()
                .stroke(Palette.meterLit.opacity(0.5 * glow * (1 - glow * 0.4)), lineWidth: 2)
                .scaleEffect(1 + 1.6 * glow))
    }
}

/// The light travelling down a connecting line: a short bright capsule, `along`
/// of the way down, or nothing while it is elsewhere.
private struct Runner: View {
    let along: Double?
    let strength: Double

    var body: some View {
        GeometryReader { geo in
            if let along {
                let length = min(18, geo.size.height * 0.6)
                Capsule()
                    .fill(Palette.meterLit)
                    .frame(width: 4, height: length)
                    .shadow(color: Palette.meterLit.opacity(0.7), radius: 4)
                    .position(x: geo.size.width / 2,
                              y: length / 2 + (geo.size.height - length) * along)
                    .opacity(strength * min(1, along * 6, (1 - along) * 6))
            }
        }
        .allowsHitTesting(false)
    }
}
