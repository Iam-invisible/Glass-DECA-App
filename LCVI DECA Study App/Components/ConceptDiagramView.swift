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

    var body: some View {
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
    private static let beat = 0.1
    private static let lead = 0.18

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
    private var glance: Bool { scale > 0 }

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
    private var glance: Bool { scale > 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Canvas { context, size in
                let count = max(stages.count, 1)
                let rect = CGRect(x: 2, y: 8, width: size.width - 4, height: size.height - 16)
                // Smooth hump: slow start, steep rise, a plateau, then decline.
                var curve = Path()
                let steps = 60
                for i in 0...steps {
                    let t = Double(i) / Double(steps)
                    let rise = 1 / (1 + exp(-11 * (t - 0.32)))
                    let fall = 1 - 0.75 * max(0, (t - 0.72) / 0.28) * max(0, (t - 0.72) / 0.28)
                    let value = rise * fall
                    let point = CGPoint(x: rect.minX + rect.width * t,
                                        y: rect.maxY - rect.height * value)
                    i == 0 ? curve.move(to: point) : curve.addLine(to: point)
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
                context.stroke(curve, with: .color(Palette.accent),
                               style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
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
}

/// Numbered steps down the page, joined by a line. Vertical rather than
/// across, so six steps read at any text size on a 375pt phone.
private struct StepStages: View {
    let stages: [ConceptDiagram.Item]
    let cycles: Bool
    @Environment(\.conceptDiagramScale) private var scale
    private var glance: Bool { scale > 0 }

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
                            .diagramPiece(1 + index * 2, .pop)
                        if index < stages.count - 1 {
                            Rectangle()
                                .fill(Palette.stroke)
                                .frame(width: 2)
                                .frame(minHeight: 14, maxHeight: .infinity)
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
    private var glance: Bool { scale > 0 }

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
    private var glance: Bool { scale > 0 }

    var body: some View {
        AdaptiveStack(horizontalSpacing: 8, verticalSpacing: 8) {
            column(left, first: 1, from: .fromLeading)
            column(right, first: 2, from: .fromTrailing)
        }
    }

    /// Each column slides in from its own side, then its items follow,
    /// alternating sides so the two lists fill together.
    private func column(_ side: ConceptDiagram.Side, first: Int, from: Entrance) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(side.title)
                .font(.appSans(glance ? 17 * scale : 15, weight: .semibold))
                .foregroundStyle(Palette.textPrimary)
            ForEach(Array(side.items.enumerated()), id: \.offset) { position, item in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Circle().fill(Palette.accent).frame(width: 5, height: 5)
                        .alignmentGuide(.firstTextBaseline) { $0[.bottom] }
                    Text(item)
                        .font(glance ? Font.custom(AppType.regular, size: 16 * scale, relativeTo: .callout) : .appFootnote)
                        .foregroundStyle(Palette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .diagramPiece(first + 2 + position * 2, .rise)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Palette.cardSunken))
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
    private var glance: Bool { scale > 0 }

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
                op(ops[index]).diagramPiece(2 + index * 2, .pop)
            }
        }
    }

    /// The terms pop in one at a time with their operators between them, and
    /// the result drops in last with a bounce, so the sum reads in order.
    private func piece(_ index: Int, _ part: ConceptDiagram.Part) -> some View {
        let isResult = index == parts.count - 1 && ops.last == "="
        return block(part, isResult: isResult)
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
    private var glance: Bool { scale > 0 }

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
                            .padding(.top, 4)
                            .diagramPiece(1 + index * 2, .pop)
                        if index < points.count - 1 {
                            Rectangle()
                                .fill(Palette.stroke)
                                .frame(width: 2)
                                .frame(minHeight: 12, maxHeight: .infinity)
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

