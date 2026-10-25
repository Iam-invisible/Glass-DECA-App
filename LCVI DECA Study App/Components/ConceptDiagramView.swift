//
//  ConceptDiagramView.swift
//  LCVI DECA Study App
//
//  Draws a concept page's diagram (Models/Concept.swift). A chart goes through
//  `QuestionFigureView`, the same renderer the bank's questions use, so the two
//  cannot drift; the other four kinds are built from shapes and text here. All
//  of it follows the theme and both schemes, and none of it is an image.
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
//  slide in from their own sides, and an equation's result lands last with a
//  bounce. The page always draws it finished (`.still`), and so does Reduce
//  Motion.
//
//  Once built, a playing diagram keeps moving: a light travels through it in
//  the order it is read, lifting each piece as it passes. Steps glow in turn
//  with a light running down the line between them, a dot rides the curve,
//  light climbs a pyramid, a spotlight crosses a matrix, a split's points
//  light alternately while its columns sway, a pulse runs through an equation
//  and flares on the result, a marker travels down a timeline, and a sheen
//  crosses a chart. One `TimelineView` drives all of it (`LiveClock`), paused
//  unless the card is on screen, so the page and every other card cost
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
            if diagram.kind != .chart {
                Text(diagram.title)
                    .font(glance > 0 ? .appSans(14 * glance, weight: .semibold) : .appCaptionBold)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .diagramPiece(0, .rise)
            }
            content
                .environment(\.conceptDiagramScale, glance)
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
                QuestionFigureView(figure: figure, chartHeight: 190 * max(1, glance))
                    .modifier(ChartSheen())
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

// MARK: - Matrix

private struct MatrixDiagram: View {
    let cells: [ConceptDiagram.Item]
    let xLabel: String?
    let yLabel: String?
    @Environment(\.conceptDiagramScale) private var scale
    @Environment(\.conceptDiagramTime) private var time
    private var glance: Bool { scale > 0 }

    /// A spotlight crosses the grid in reading order, one cell at a time.
    private var live: LiveClock? { LiveClock(time, after: 8) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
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
            .font(.appCaptionBold)
            .foregroundStyle(Palette.textSecondary)
    }

    @ViewBuilder
    private func cell(_ index: Int) -> some View {
        if cells.indices.contains(index) {
            let item = cells[index]
            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.appSans(glance ? 17 * scale : 15, weight: .semibold))
                    .foregroundStyle(Palette.textPrimary)
                if let note = item.note {
                    Text(note)
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            // On a feed card a cell is as tall as its words, matched across
            // its row; a fixed minimum left the short cells half empty.
            .frame(maxWidth: .infinity, minHeight: glance ? nil : 84,
                   maxHeight: glance ? .infinity : nil, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Palette.cardSunken))
            .modifier(Spotlight(glow: live?.glow(index, count: 4, period: 1.1) ?? 0, radius: 12))
            // Reading order, so the grid fills the way it is read.
            .diagramPiece(2 + index + (index >= 2 ? 1 : 0), .pop)
        }
    }
}

// MARK: - Stages

/// A rise and fall, divided into stages: the product life cycle's shape.
private struct CurveStages: View {
    let stages: [ConceptDiagram.Item]
    @Environment(\.conceptDiagramScale) private var scale
    @Environment(\.conceptDiagramTime) private var time
    private var glance: Bool { scale > 0 }

    /// A dot of light rides the curve, start to finish, and lifts the name of
    /// the stage it is passing through.
    private var live: LiveClock? { LiveClock(time, after: 2 + stages.count * 2) }
    private static let ride = 3.2

    /// Smooth hump: slow start, steep rise, a plateau, then decline.
    private static func height(_ t: Double) -> Double {
        let rise = 1 / (1 + exp(-11 * (t - 0.32)))
        let fall = 1 - 0.75 * max(0, (t - 0.72) / 0.28) * max(0, (t - 0.72) / 0.28)
        return rise * fall
    }

    /// How far along the curve the dot is, 0 to 1, with a beat of rest at
    /// the end before it starts again.
    private var along: Double? {
        guard let live else { return nil }
        let u = live.t.truncatingRemainder(dividingBy: Self.ride + 0.6) / Self.ride
        return min(1, u)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Canvas { context, size in
                let count = max(stages.count, 1)
                let rect = CGRect(x: 2, y: 8, width: size.width - 4, height: size.height - 16)
                func point(_ t: Double) -> CGPoint {
                    CGPoint(x: rect.minX + rect.width * t, y: rect.maxY - rect.height * Self.height(t))
                }
                var curve = Path()
                let steps = 60
                for i in 0...steps {
                    let t = Double(i) / Double(steps)
                    i == 0 ? curve.move(to: point(t)) : curve.addLine(to: point(t))
                }
                var baseline = Path()
                baseline.move(to: CGPoint(x: rect.minX, y: rect.maxY))
                baseline.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
                context.stroke(baseline, with: .color(Palette.stroke), lineWidth: 1)
                for i in 1..<count {
                    let x = rect.minX + rect.width * CGFloat(i) / CGFloat(count)
                    var divider = Path()
                    divider.move(to: CGPoint(x: x, y: rect.minY))
                    divider.addLine(to: CGPoint(x: x, y: rect.maxY))
                    context.stroke(divider, with: .color(Palette.stroke),
                                   style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                }
                // The ground the dot has covered fills in behind it.
                if let along, let live, along > 0 {
                    var covered = Path()
                    covered.move(to: CGPoint(x: rect.minX, y: rect.maxY))
                    let reach = Int(Double(steps) * along)
                    for i in 0...max(reach, 1) {
                        covered.addLine(to: point(min(along, Double(i) / Double(steps))))
                    }
                    covered.addLine(to: point(along))
                    covered.addLine(to: CGPoint(x: point(along).x, y: rect.maxY))
                    covered.closeSubpath()
                    context.fill(covered, with: .linearGradient(
                        Gradient(colors: [Palette.accent.opacity(0.22 * live.strength), Palette.accent.opacity(0)]),
                        startPoint: CGPoint(x: 0, y: rect.minY), endPoint: CGPoint(x: 0, y: rect.maxY)))
                }
                context.stroke(curve, with: .color(Palette.accent),
                               style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                if let along, let live {
                    // A short trail behind the dot, then the dot in a halo.
                    for k in stride(from: 8, through: 1, by: -1) {
                        let back = along - Double(k) * 0.012
                        guard back > 0 else { continue }
                        let p = point(back)
                        let r = 2.5 + 2 * (1 - CGFloat(k) / 8)
                        context.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                                     with: .color(Palette.accent.opacity(0.35 * (1 - Double(k) / 9) * live.strength)))
                    }
                    let p = point(along)
                    let halo: CGFloat = 13 * min(1.6, max(1, scale))
                    context.fill(Path(ellipseIn: CGRect(x: p.x - halo, y: p.y - halo, width: halo * 2, height: halo * 2)),
                                 with: .radialGradient(Gradient(colors: [Palette.accent.opacity(0.45 * live.strength),
                                                                         Palette.accent.opacity(0)]),
                                                       center: p, startRadius: 0, endRadius: halo))
                    context.fill(Path(ellipseIn: CGRect(x: p.x - 5.5, y: p.y - 5.5, width: 11, height: 11)),
                                 with: .color(Palette.accent.opacity(live.strength)))
                    context.fill(Path(ellipseIn: CGRect(x: p.x - 2.5, y: p.y - 2.5, width: 5, height: 5)),
                                 with: .color(Palette.canvas.opacity(live.strength)))
                }
            }
            .frame(height: glance ? 150 * scale : 110)
            .diagramPiece(1, .wipe)

            HStack(alignment: .top, spacing: 4) {
                ForEach(Array(stages.enumerated()), id: \.offset) { index, stage in
                    Text(stage.title)
                        .font(glance ? .appSans(14 * scale, weight: .semibold) : .appCaptionBold)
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
            if !glance { StageNotes(stages: stages, numbered: false) }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
            .fill(Palette.cardSunken))
    }

    /// How lit stage `index`'s name is: 1 while the dot is in that stage,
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

    /// Each step glows in turn and a light runs down the line to the next.
    private var live: LiveClock? { LiveClock(time, after: 1 + stages.count * 2) }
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
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(stages.enumerated()), id: \.offset) { index, stage in
                HStack(alignment: .top, spacing: 12) {
                    VStack(spacing: 0) {
                        Text("\(index + 1)")
                            .font(.numeric(glance ? 15 * scale : 13, weight: .semibold))
                            .foregroundStyle(Palette.canvas)
                            .frame(width: glance ? 30 * scale : 26, height: glance ? 30 * scale : 26)
                            .background(Circle().fill(Palette.accent))
                            .modifier(Beacon(glow: glow(index)))
                            .diagramPiece(1 + index * 2, .pop)
                        if index < stages.count - 1 {
                            Rectangle()
                                .fill(Palette.stroke)
                                .frame(width: 2)
                                .frame(minHeight: 14, maxHeight: .infinity)
                                .overlay(Runner(along: travel(index), strength: live?.strength ?? 0))
                                .diagramPiece(2 + index * 2, .drawDown)
                        }
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(stage.title)
                            .font(.appSans(glance ? 17 * scale : 15, weight: .semibold))
                            .foregroundStyle(Palette.textPrimary)
                        if !glance, let note = stage.note {
                            Text(note)
                                .font(.appFootnote)
                                .foregroundStyle(Palette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.top, glance ? 4 * scale : 3)
                    .padding(.bottom, index < stages.count - 1 ? (glance ? 16 * scale : 12) : 0)
                    .modifier(Lift(glow: glow(index), slide: 5))
                    .diagramPiece(1 + index * 2, .fromLeading)
                    Spacer(minLength: 0)
                }
            }
            if cycles {
                Label("Then it starts again", systemImage: "arrow.triangle.2.circlepath")
                    .font(.appCaptionBold)
                    .foregroundStyle(Palette.textSecondary)
                    .padding(.top, 10)
                    .diagramPiece(1 + stages.count * 2, .rise)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
            .fill(Palette.cardSunken))
    }
}

private struct StageNotes: View {
    let stages: [ConceptDiagram.Item]
    let numbered: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(stages.enumerated()), id: \.offset) { _, stage in
                if let note = stage.note {
                    (Text(stage.title + ": ").font(.appSans(13, weight: .semibold))
                        .foregroundColor(Palette.textPrimary)
                     + Text(note).font(.appFootnote).foregroundColor(Palette.textSecondary))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

// MARK: - Pyramid

private struct PyramidDiagram: View {
    let levels: [ConceptDiagram.Item]
    @Environment(\.conceptDiagramScale) private var scale
    @Environment(\.conceptDiagramTime) private var time
    private var glance: Bool { scale > 0 }

    /// Light climbs the pyramid from the base to the apex, rests there, and
    /// starts up again.
    private var live: LiveClock? { LiveClock(time, after: 1 + levels.count * 2) }

    private func glow(_ index: Int) -> Double {
        live?.glow(levels.count - 1 - index, count: levels.count, period: 0.7, hold: 0.8, wraps: false) ?? 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 4) {
                ForEach(Array(levels.enumerated()), id: \.offset) { index, level in
                    let width = widthFraction(index)
                    Text(level.title)
                        .font(.appSans(glance ? 15 * scale : 13, weight: .semibold))
                        .foregroundStyle(index == 0 ? Palette.canvas : Palette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 8)
                        .frame(height: glance ? 46 * scale : 34)
                        .frame(maxWidth: .infinity)
                        .background(
                            Trapezoid(topInset: topInset(index))
                                .fill(index == 0 ? Palette.accent : Palette.accentSoft)
                        )
                        .overlay(
                            Trapezoid(topInset: topInset(index))
                                // Accent on a pale level, white on the filled
                                // apex, so the light shows on both (§8.41).
                                .fill((index == 0 ? Color.white : Palette.accent)
                                    .opacity((index == 0 ? 0.3 : 0.22) * glow(index)))
                        )
                        .scaleEffect(1 + 0.05 * glow(index))
                        .shadow(color: Palette.accent.opacity(0.35 * glow(index)), radius: 10 * glow(index))
                        .zIndex(glow(index))
                        .containerRelativeWidth(width)
                        // Built from the base up.
                        .diagramPiece(1 + (levels.count - 1 - index) * 2, .rise)
                }
            }
            .frame(maxWidth: .infinity)
            if !glance { StageNotes(stages: levels, numbered: false) }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
            .fill(Palette.cardSunken))
    }

    /// The top level is the narrowest; each one below widens to the base.
    private func widthFraction(_ index: Int) -> CGFloat {
        let count = max(levels.count, 1)
        return 0.42 + 0.58 * CGFloat(index + 1) / CGFloat(count)
    }

    /// Each level's top edge is the width of the level above's base, so the
    /// stack reads as one pyramid. The apex is cut flat at half its base,
    /// which leaves room for a title.
    private func topInset(_ index: Int) -> CGFloat {
        let bottom = widthFraction(index)
        let top = index == 0 ? bottom * 0.5 : widthFraction(index - 1)
        return max(0, (bottom - top) / bottom / 2)
    }
}

private struct Trapezoid: Shape {
    /// Each top corner sits this fraction of the width in from the side.
    var topInset: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let inset = rect.width * topInset
        path.move(to: CGPoint(x: rect.minX + inset, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - inset, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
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

private struct SplitDiagram: View {
    let left: ConceptDiagram.Side
    let right: ConceptDiagram.Side
    @Environment(\.conceptDiagramScale) private var scale
    @Environment(\.conceptDiagramTime) private var time
    private var glance: Bool { scale > 0 }

    /// The points light one at a time, crossing from side to side so the two
    /// are read against each other, while the columns sway like the pans of
    /// a scale.
    private var live: LiveClock? {
        LiveClock(time, after: 3 + 2 * max(left.items.count, right.items.count))
    }

    var body: some View {
        AdaptiveStack(horizontalSpacing: 8, verticalSpacing: 8) {
            column(left, first: 1, from: .fromLeading, isLeft: true)
            column(right, first: 2, from: .fromTrailing, isLeft: false)
        }
    }

    /// The order the points light in: left, right, left, right, then the rest
    /// of the longer side.
    private func turn(_ position: Int, isLeft: Bool) -> Int {
        let shorter = min(left.items.count, right.items.count)
        if position < shorter { return position * 2 + (isLeft ? 0 : 1) }
        return shorter * 2 + (position - shorter)
    }

    private func glow(_ position: Int, isLeft: Bool) -> Double {
        live?.glow(turn(position, isLeft: isLeft), count: left.items.count + right.items.count,
                   period: 0.85) ?? 0
    }

    private func sway(isLeft: Bool) -> CGFloat {
        guard let live else { return 0 }
        return CGFloat(3.5 * sin(live.t * 1.7 + (isLeft ? 0 : .pi)) * live.strength)
    }

    /// Each column slides in from its own side, then its items follow,
    /// alternating sides so the two lists fill together.
    private func column(_ side: ConceptDiagram.Side, first: Int, from: Entrance, isLeft: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(side.title)
                .font(.appSans(glance ? 17 * scale : 15, weight: .semibold))
                .foregroundStyle(Palette.textPrimary)
            ForEach(Array(side.items.enumerated()), id: \.offset) { position, item in
                let lit = glow(position, isLeft: isLeft)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Circle().fill(Palette.accent).frame(width: 5, height: 5)
                        .scaleEffect(1 + 1.1 * lit)
                        .shadow(color: Palette.accent.opacity(0.6 * lit), radius: 4 * lit)
                        .alignmentGuide(.firstTextBaseline) { $0[.bottom] }
                    Text(item)
                        .font(glance ? Font.custom(AppType.regular, size: 16 * scale, relativeTo: .callout) : .appFootnote)
                        .foregroundStyle(Palette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .modifier(Lift(glow: lit, slide: 3))
                .diagramPiece(first + 2 + position * 2, .rise)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Palette.cardSunken))
        .offset(y: sway(isLeft: isLeft))
        .diagramPiece(first, from)
    }
}

// MARK: - Equation

/// A formula drawn as blocks: what each term is, and its figure from the
/// page's example. Always across the card, with labels wrapping inside their
/// blocks, and down it only at the accessibility sizes. Measured, a
/// three-block equation with 12-character labels is about 334pt on one line
/// against a 375pt phone's 335, so letting it stack whenever a label would not
/// fit on one line stacked most of them, and a stacked equation is four times
/// the height a feed card can spare.
///
/// The gaps are tight on purpose: on an iPhone 8 a four-block equation keeps
/// about 47pt of label per block on the page.
private struct EquationDiagram: View {
    let parts: [ConceptDiagram.Part]
    let ops: [String]
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.conceptDiagramScale) private var scale
    @Environment(\.conceptDiagramTime) private var time
    private var glance: Bool { scale > 0 }

    /// A pulse runs through the terms in the order the sum is read, jumping
    /// each operator, and rests on the result, which flares.
    private var live: LiveClock? { LiveClock(time, after: parts.count * 2) }
    private static let period = 0.6

    private var pulse: Double? {
        live?.position(count: parts.count, period: Self.period, hold: 1.1)
    }

    private func glow(at place: Double) -> Double {
        guard let pulse, let live else { return 0 }
        let x = max(0, 1 - abs(pulse - place) * 1.4)
        return x * x * (3 - 2 * x) * live.strength
    }

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 6) { column }
        } else {
            HStack(alignment: .center, spacing: 4) { row }
        }
    }

    @ViewBuilder
    private var row: some View {
        ForEach(Array(parts.enumerated()), id: \.offset) { index, part in
            piece(index, part)
            if index < ops.count {
                op(ops[index])
                    .scaleEffect(1 + 0.45 * glow(at: Double(index) + 0.5))
                    .diagramPiece(2 + index * 2, .pop)
            }
        }
    }

    /// The terms pop in one at a time with their operators between them, and
    /// the result drops in last with a bounce, so the sum reads in order.
    private func piece(_ index: Int, _ part: ConceptDiagram.Part) -> some View {
        let isResult = index == parts.count - 1 && ops.last == "="
        let lit = glow(at: Double(index))
        return block(part, isResult: isResult)
            .modifier(Spotlight(glow: lit, radius: 12, flare: isResult))
            .diagramPiece(1 + index * 2 + (isResult ? 1 : 0), isResult ? .slam : .pop)
    }

    @ViewBuilder
    private var column: some View {
        ForEach(Array(parts.enumerated()), id: \.offset) { index, part in
            block(part, isResult: index == parts.count - 1 && ops.last == "=")
                .frame(maxWidth: .infinity, alignment: .leading)
            if index < ops.count {
                op(ops[index]).padding(.leading, 14)
            }
        }
    }

    private func block(_ part: ConceptDiagram.Part, isResult: Bool) -> some View {
        VStack(spacing: 4) {
            if let value = part.value {
                Text(value)
                    .font(.numeric(glance ? 23 * scale : 18, weight: .semibold))
                    .foregroundStyle(isResult ? Palette.canvas : Palette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Text(part.label)
                .font(glance ? .appSans(12 * scale, weight: .semibold) : .appCaptionBold)
                .foregroundStyle(isResult ? Palette.canvas : Palette.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 5)
        .padding(.vertical, glance ? 16 * scale : 10)
        .frame(maxWidth: .infinity, minHeight: glance ? 92 * scale : 64)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(isResult ? Palette.accent : Palette.cardSunken))
    }

    /// The system face rather than Manrope: Manrope's ÷ has dots so small
    /// that at 20pt it reads as a +, which on an equation is a wrong sum.
    private func op(_ symbol: String) -> some View {
        Text(symbol)
            .font(.system(size: 20, weight: .semibold))
            .foregroundStyle(Palette.accent)
            .frame(minWidth: 10)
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
                HStack(alignment: .top, spacing: 10) {
                    Text(point.at)
                        .font(glance ? .appSans(14 * scale, weight: .semibold) : .appCaptionBold)
                        .foregroundStyle(Palette.accent)
                        .frame(width: glance ? 72 * scale : 72, alignment: .trailing)
                        .padding(.top, 2)
                        .diagramPiece(1 + index * 2, .fromLeading)
                    VStack(spacing: 0) {
                        Circle()
                            .fill(Palette.accent)
                            .frame(width: 11, height: 11)
                            .modifier(Ripple(glow: glow(index)))
                            .padding(.top, 4)
                            .diagramPiece(1 + index * 2, .pop)
                        if index < points.count - 1 {
                            Rectangle()
                                .fill(Palette.stroke)
                                .frame(width: 2)
                                .frame(minHeight: 12, maxHeight: .infinity)
                                .overlay(Runner(along: travel(index), strength: live?.strength ?? 0))
                                .diagramPiece(2 + index * 2, .drawDown)
                        }
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(point.title)
                            .font(.appSans(glance ? 17 * scale : 15, weight: .semibold))
                            .foregroundStyle(Palette.textPrimary)
                        if !glance, let note = point.note {
                            Text(note)
                                .font(.appFootnote)
                                .foregroundStyle(Palette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.bottom, index < points.count - 1 ? (glance ? 18 * scale : 10) : 0)
                    .modifier(Lift(glow: glow(index), slide: 5))
                    .diagramPiece(1 + index * 2, .fromTrailing)
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
            .fill(Palette.cardSunken))
    }
}


// MARK: - Live pieces

/// A piece the light is on: an accent edge, a lift and a soft glow under it.
/// `flare` is for an equation's result, which takes a wider halo.
private struct Spotlight: ViewModifier {
    let glow: Double
    let radius: CGFloat
    var flare = false

    func body(content: Content) -> some View {
        content
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(Palette.accent.opacity(glow), lineWidth: 2))
            // The result sits right against its "=", so it flares with
            // light rather than size.
            .scaleEffect(1 + (flare ? 0.02 : 0.035) * glow)
            .shadow(color: Palette.accent.opacity((flare ? 0.55 : 0.3) * glow),
                    radius: (flare ? 16 : 9) * glow, y: 3 * glow)
            .zIndex(glow)
    }
}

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
                .stroke(Palette.accent.opacity(0.35 * glow), lineWidth: 5)
                .scaleEffect(1 + 0.35 * glow))
            .shadow(color: Palette.accent.opacity(0.55 * glow), radius: 8 * glow)
    }
}

/// A timeline mark the light reaches: it swells and a ring ripples out.
private struct Ripple: ViewModifier {
    let glow: Double

    func body(content: Content) -> some View {
        content
            .scaleEffect(1 + 0.5 * glow)
            .background(Circle()
                .stroke(Palette.accent.opacity(0.5 * glow * (1 - glow * 0.4)), lineWidth: 2)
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
                    .fill(Palette.accent)
                    .frame(width: 4, height: length)
                    .shadow(color: Palette.accent.opacity(0.7), radius: 4)
                    .position(x: geo.size.width / 2,
                              y: length / 2 + (geo.size.height - length) * along)
                    .opacity(strength * min(1, along * 6, (1 - along) * 6))
            }
        }
        .allowsHitTesting(false)
    }
}

/// A sheen crossing a chart every few seconds, masked to the chart's own ink
/// so it lights the bars and the line rather than the gaps.
private struct ChartSheen: ViewModifier {
    @Environment(\.conceptDiagramTime) private var time

    func body(content: Content) -> some View {
        content.overlay {
            if let live = LiveClock(time, after: 2) {
                GeometryReader { geo in
                    let cycle = 3.2
                    let u = live.t.truncatingRemainder(dividingBy: cycle) / 1.4
                    if u < 1 {
                        LinearGradient(colors: [.clear, Palette.accent.opacity(0.55), .clear],
                                       startPoint: .leading, endPoint: .trailing)
                            .frame(width: geo.size.width * 0.3)
                            .offset(x: (u * 1.6 - 0.3) * geo.size.width)
                            .opacity(live.strength)
                    }
                }
                .mask(content)
                .allowsHitTesting(false)
            }
        }
    }
}
