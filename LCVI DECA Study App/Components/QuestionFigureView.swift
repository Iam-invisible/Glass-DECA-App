//
//  QuestionFigureView.swift
//  LCVI DECA Study App
//
//  Draws a question's chart (Models/QuestionFigure.swift). One Canvas per
//  chart, coloured from the palette so it follows the theme and both schemes,
//  and no images, so a chart is data rather than kilobytes (§5's no-Metal,
//  no-raster rule for anything the app can draw). VoiceOver reads the title
//  and the author's summary, which carries the values the question needs.
//

import SwiftUI

struct QuestionFigureView: View {
    let figure: QuestionFigure
    /// Taller on a concept feed card, where a chart is the whole picture.
    var chartHeight: CGFloat = 190

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(figure.title)
                .font(.appFootnote)
                .foregroundStyle(Palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if figure.type == .table {
                FigureTable(columns: figure.columns ?? [], rows: figure.rows ?? [])
            } else {
                Canvas { context, size in
                    FigurePainter(figure: figure).draw(in: &context, size: size)
                }
                .frame(height: chartHeight)
                if !legend.isEmpty {
                    FigureLegend(items: legend)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(figure.title)
        .accessibilityValue(figure.summary)
    }

    private var legend: [FigureLegend.Item] {
        switch figure.type {
        case .line:
            let series = figure.series ?? []
            guard series.count > 1 else { return [] }
            return series.enumerated().map { FigureLegend.Item(name: $1.name, color: FigurePainter.seriesColor($0), dashed: $0 == 1) }
        case .breakEven:
            return [.init(name: "Revenue", color: Palette.meterLit, dashed: false),
                    .init(name: "Total cost", color: Palette.textPrimary, dashed: false),
                    .init(name: "Fixed cost", color: Palette.textSecondary, dashed: true)]
        case .pareto:
            return [.init(name: "Count", color: Palette.meterLit, dashed: false),
                    .init(name: "Cumulative %", color: Palette.emphasis, dashed: false)]
        case .control:
            return [.init(name: "Measurements", color: Palette.meterLit, dashed: false),
                    .init(name: "Control limits", color: Palette.danger, dashed: true)]
        default:
            return []
        }
    }
}

// MARK: - Painter

private struct FigurePainter {
    let figure: QuestionFigure

    static func seriesColor(_ index: Int) -> Color {
        index == 0 ? Palette.meterLit : Palette.textSecondary
    }

    func draw(in ctx: inout GraphicsContext, size: CGSize) {
        switch figure.type {
        case .control:      control(&ctx, size)
        case .line:         line(&ctx, size)
        case .bar:          bars(&ctx, size, labels: figure.categories ?? [], values: figure.values ?? [], gap: 0.4)
        case .histogram:    bars(&ctx, size, labels: figure.bins ?? [], values: figure.counts ?? [], gap: 0.06)
        case .pareto:       pareto(&ctx, size)
        case .breakEven:    breakEven(&ctx, size)
        case .supplyDemand: supplyDemand(&ctx, size)
        case .table:        break
        }
    }

    // MARK: Frame and axes

    private func plotRect(_ size: CGSize, right: CGFloat = 10) -> CGRect {
        CGRect(x: 40, y: 8, width: max(1, size.width - 40 - right), height: max(1, size.height - 8 - 30))
    }

    private struct Scale {
        let lo: Double, hi: Double, step: Double
        func y(_ v: Double, _ r: CGRect) -> CGFloat { r.maxY - CGFloat((v - lo) / (hi - lo)) * r.height }
        func x(_ v: Double, _ r: CGRect) -> CGFloat { r.minX + CGFloat((v - lo) / (hi - lo)) * r.width }
        var ticks: [Double] { stride(from: lo, through: hi + step / 2, by: step).map { $0 } }
    }

    private func nice(_ lo: Double, _ hi: Double, zero: Bool) -> Scale {
        var lo = lo, hi = hi
        if zero { lo = min(0, lo); hi = max(0, hi) }
        if hi - lo < 1e-9 { hi = lo + 1 }
        let raw = (hi - lo) / 4
        let mag = pow(10, floor(log10(raw)))
        let norm = raw / mag
        let step = (norm < 1.5 ? 1 : norm < 3 ? 2 : norm < 7 ? 5 : 10) * mag
        return Scale(lo: floor(lo / step) * step, hi: ceil(hi / step) * step, step: step)
    }

    private func yAxis(_ ctx: inout GraphicsContext, _ r: CGRect, _ s: Scale) {
        for t in s.ticks {
            let y = s.y(t, r)
            var p = Path(); p.move(to: CGPoint(x: r.minX, y: y)); p.addLine(to: CGPoint(x: r.maxX, y: y))
            ctx.stroke(p, with: .color(Palette.stroke), lineWidth: 0.5)
            label(&ctx, Self.short(t), at: CGPoint(x: r.minX - 5, y: y), anchor: .trailing)
        }
    }

    private static let labelSize: CGFloat = 11
    private static let labelLine: CGFloat = 13

    private func width(_ ctx: GraphicsContext, _ text: String) -> CGFloat {
        ctx.resolve(Text(text).font(.custom(AppType.medium, fixedSize: Self.labelSize)))
            .measure(in: CGSize(width: 1000, height: 100)).width
    }

    /// Names under the bars, wrapped into the room each one has. Drawn on one
    /// line they ran into each other as soon as a name had two words. Where a
    /// single word is wider than its slot, every second name drops below the
    /// others, so all of them are still there to read.
    private func wrapped(_ ctx: GraphicsContext, _ labels: [String], slot: CGFloat) -> (lines: [[String]], drop: Int) {
        let words = labels.flatMap { $0.split(separator: " ").map(String.init) }
        let widest = words.map { width(ctx, $0) }.max() ?? 0
        let drops = labels.count > 1 && widest > slot - 3
        let room = slot * (drops ? 2 : 1) - 4
        let lines = labels.map { text -> [String] in
            var out: [String] = []
            for word in text.split(separator: " ").map(String.init) {
                if let last = out.last, width(ctx, last + " " + word) <= room {
                    out[out.count - 1] = last + " " + word
                } else {
                    out.append(word)
                }
            }
            return out
        }
        // How many rows down the second set starts: under the tallest of the
        // first.
        let first = lines.enumerated().filter { $0.offset % 2 == 0 }.map(\.element.count).max() ?? 1
        return (lines, drops ? first : 0)
    }

    /// The plot, leaving as much under it as the longest name needs.
    private func plotRect(_ ctx: GraphicsContext, _ size: CGSize, names: [String], right: CGFloat = 10) -> CGRect {
        var r = plotRect(size, right: right)
        let (lines, drop) = wrapped(ctx, names, slot: r.width / CGFloat(max(1, names.count)))
        let rows = lines.enumerated().map { $1.count + ($0 % 2 == 1 ? drop : 0) }.max() ?? 1
        let extra = CGFloat(max(0, rows - 1)) * Self.labelLine
        r.size.height = max(1, r.height - extra)
        return r
    }

    private func xLabels(_ ctx: inout GraphicsContext, _ r: CGRect, _ labels: [String], centers: [CGFloat]) {
        let (lines, drop) = wrapped(ctx, labels, slot: r.width / CGFloat(max(1, labels.count)))
        for (i, one) in lines.enumerated() where i < centers.count {
            for (row, text) in one.enumerated() {
                let down = CGFloat(row + (i % 2 == 1 ? drop : 0))
                label(&ctx, text, at: CGPoint(x: centers[i], y: r.maxY + 14 + down * Self.labelLine),
                      anchor: .center)
            }
        }
    }

    private func label(_ ctx: inout GraphicsContext, _ text: String, at point: CGPoint,
                       anchor: UnitPoint, color: Color = Palette.textSecondary, bold: Bool = false) {
        ctx.draw(Text(text).font(.custom(bold ? AppType.semibold : AppType.medium, fixedSize: Self.labelSize))
                    .foregroundColor(color),
                 at: point, anchor: anchor)
    }

    private func dash(_ ctx: inout GraphicsContext, _ path: Path, _ color: Color, width: CGFloat = 1) {
        ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, dash: [4, 3]))
    }

    static func short(_ v: Double) -> String {
        let a = abs(v)
        if a >= 1_000_000 { return trim(v / 1_000_000) + "M" }
        if a >= 10_000 { return trim(v / 1_000) + "k" }
        return trim(v)
    }

    private static func trim(_ v: Double) -> String {
        if v.rounded() == v { return String(Int(v)) }
        return String(format: "%.2f", v)
            .replacingOccurrences(of: #"0+$"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\.$"#, with: "", options: .regularExpression)
    }

    private func centers(_ count: Int, _ r: CGRect) -> [CGFloat] {
        guard count > 0 else { return [] }
        let slot = r.width / CGFloat(count)
        return (0..<count).map { r.minX + slot * (CGFloat($0) + 0.5) }
    }

    private func polyline(_ points: [CGPoint]) -> Path {
        var p = Path()
        for (i, pt) in points.enumerated() { i == 0 ? p.move(to: pt) : p.addLine(to: pt) }
        return p
    }

    // MARK: Charts

    private func control(_ ctx: inout GraphicsContext, _ size: CGSize) {
        let values = figure.values ?? [], labels = figure.labels ?? []
        guard let ucl = figure.ucl, let lcl = figure.lcl, let center = figure.center, !values.isEmpty else { return }
        let r = plotRect(ctx, size, names: labels, right: 34)
        let span = ucl - lcl
        let s = nice(min(values.min() ?? lcl, lcl) - span * 0.1, max(values.max() ?? ucl, ucl) + span * 0.1, zero: false)
        yAxis(&ctx, r, s)
        for (value, name, color) in [(ucl, "UCL", Palette.danger), (center, "CL", Palette.textSecondary), (lcl, "LCL", Palette.danger)] {
            var p = Path(); p.move(to: CGPoint(x: r.minX, y: s.y(value, r))); p.addLine(to: CGPoint(x: r.maxX, y: s.y(value, r)))
            name == "CL" ? ctx.stroke(p, with: .color(color), lineWidth: 1) : dash(&ctx, p, color)
            label(&ctx, name, at: CGPoint(x: r.maxX + 4, y: s.y(value, r)), anchor: .leading, color: color, bold: true)
        }
        let xs = centers(values.count, r)
        let pts = values.enumerated().map { CGPoint(x: xs[$0], y: s.y($1, r)) }
        ctx.stroke(polyline(pts), with: .color(Palette.meterLit), lineWidth: 2.5)
        for (i, pt) in pts.enumerated() {
            let out = values[i] > ucl || values[i] < lcl
            let d: CGFloat = out ? 9 : 6
            ctx.fill(Path(ellipseIn: CGRect(x: pt.x - d / 2, y: pt.y - d / 2, width: d, height: d)),
                     with: .color(out ? Palette.danger : Palette.meterLit))
        }
        xLabels(&ctx, r, labels, centers: xs)
    }

    private func line(_ ctx: inout GraphicsContext, _ size: CGSize) {
        let series = figure.series ?? [], labels = figure.labels ?? []
        let all = series.flatMap(\.values)
        guard !all.isEmpty else { return }
        let r = plotRect(ctx, size, names: labels)
        let s = nice(all.min() ?? 0, all.max() ?? 1, zero: (all.min() ?? 0) >= 0)
        yAxis(&ctx, r, s)
        let xs = centers(labels.count, r)
        for (i, one) in series.enumerated() {
            let pts = one.values.enumerated().compactMap { $0 < xs.count ? CGPoint(x: xs[$0], y: s.y($1, r)) : nil }
            let path = polyline(pts)
            i == 0 ? ctx.stroke(path, with: .color(Self.seriesColor(i)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                   : dash(&ctx, path, Self.seriesColor(i), width: 2)
            for pt in pts {
                ctx.fill(Path(ellipseIn: CGRect(x: pt.x - 2.5, y: pt.y - 2.5, width: 5, height: 5)),
                         with: .color(Self.seriesColor(i)))
            }
        }
        xLabels(&ctx, r, labels, centers: xs)
    }

    private func bars(_ ctx: inout GraphicsContext, _ size: CGSize, labels: [String], values: [Double],
                      gap: CGFloat, right: CGFloat = 10) {
        guard !values.isEmpty else { return }
        let r = plotRect(ctx, size, names: labels, right: right)
        let s = nice(0, values.max() ?? 1, zero: true)
        yAxis(&ctx, r, s)
        let slot = r.width / CGFloat(values.count)
        let xs = centers(values.count, r)
        for (i, v) in values.enumerated() {
            let w = slot * (1 - gap)
            let top = s.y(v, r)
            let rect = CGRect(x: xs[i] - w / 2, y: top, width: w, height: r.maxY - top)
            ctx.fill(Path(roundedRect: rect, cornerRadius: min(6, w / 4)), with: .color(Palette.meterLit))
        }
        xLabels(&ctx, r, labels, centers: xs)
    }

    private func pareto(_ ctx: inout GraphicsContext, _ size: CGSize) {
        let counts = figure.counts ?? [], labels = figure.categories ?? []
        let total = counts.reduce(0, +)
        guard total > 0 else { return }
        let r = plotRect(ctx, size, names: labels, right: 34)
        bars(&ctx, size, labels: labels, values: counts, gap: 0.3, right: 34)
        // Cumulative share on its own 0–100% axis, drawn on the right.
        let xs = centers(counts.count, r)
        var running = 0.0
        let pts = counts.enumerated().map { i, c -> CGPoint in
            running += c
            return CGPoint(x: xs[i], y: r.maxY - CGFloat(running / total) * r.height)
        }
        var ref = Path()
        ref.move(to: CGPoint(x: r.minX, y: r.maxY - 0.8 * r.height))
        ref.addLine(to: CGPoint(x: r.maxX, y: r.maxY - 0.8 * r.height))
        dash(&ctx, ref, Palette.textSecondary, width: 0.8)
        for pct in [0.0, 0.5, 0.8, 1.0] {
            label(&ctx, "\(Int(pct * 100))%", at: CGPoint(x: r.maxX + 4, y: r.maxY - CGFloat(pct) * r.height),
                  anchor: .leading, color: Palette.emphasis)
        }
        ctx.stroke(polyline(pts), with: .color(Palette.emphasis), lineWidth: 2)
        for pt in pts {
            ctx.fill(Path(ellipseIn: CGRect(x: pt.x - 3, y: pt.y - 3, width: 6, height: 6)), with: .color(Palette.emphasis))
        }
    }

    private func breakEven(_ ctx: inout GraphicsContext, _ size: CGSize) {
        guard let fixed = figure.fixedCost, let variable = figure.variableCost,
              let price = figure.price, let maxUnits = figure.maxUnits, price > variable else { return }
        let r = plotRect(size, right: 18)
        let xs = nice(0, maxUnits, zero: true)
        // Scaled for where the lines end, which is the end of the axis rather
        // than `maxUnits`, so revenue never runs out of the top.
        let ys = nice(0, max(price * xs.hi, fixed + variable * xs.hi), zero: true)
        yAxis(&ctx, r, ys)
        func pt(_ units: Double, _ money: Double) -> CGPoint { CGPoint(x: xs.x(units, r), y: ys.y(money, r)) }
        var fixedLine = Path(); fixedLine.move(to: pt(0, fixed)); fixedLine.addLine(to: pt(xs.hi, fixed))
        dash(&ctx, fixedLine, Palette.textSecondary)
        var cost = Path(); cost.move(to: pt(0, fixed)); cost.addLine(to: pt(xs.hi, fixed + variable * xs.hi))
        ctx.stroke(cost, with: .color(Palette.textPrimary), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        var revenue = Path(); revenue.move(to: pt(0, 0)); revenue.addLine(to: pt(xs.hi, price * xs.hi))
        ctx.stroke(revenue, with: .color(Palette.meterLit), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        let units = fixed / (price - variable)
        let be = pt(units, price * units)
        ctx.fill(Path(ellipseIn: CGRect(x: be.x - 4.5, y: be.y - 4.5, width: 9, height: 9)), with: .color(Palette.emphasis))
        for t in xs.ticks {
            label(&ctx, Self.short(t), at: CGPoint(x: xs.x(t, r), y: r.maxY + 12), anchor: .center)
        }
    }

    private func supplyDemand(_ ctx: inout GraphicsContext, _ size: CGSize) {
        let lines: [(String, [[Double]], Color, Bool)] = [
            ("D", figure.demand ?? [], Palette.meterLit, false),
            ("S", figure.supply ?? [], Palette.textPrimary, false),
            ("D2", figure.shiftedDemand ?? [], Palette.meterLit, true),
            ("S2", figure.shiftedSupply ?? [], Palette.textPrimary, true),
        ].filter { $0.1.count == 2 && $0.1.allSatisfy { $0.count == 2 } }
        let points = lines.flatMap { $0.1 }
        guard !points.isEmpty else { return }
        let r = plotRect(size, right: 22)
        let xs = nice(0, points.map { $0[0] }.max() ?? 1, zero: true)
        let ys = nice(0, points.map { $0[1] }.max() ?? 1, zero: true)
        yAxis(&ctx, r, ys)
        for t in xs.ticks {
            label(&ctx, Self.short(t), at: CGPoint(x: xs.x(t, r), y: r.maxY + 12), anchor: .center)
        }
        func pt(_ p: [Double]) -> CGPoint { CGPoint(x: xs.x(p[0], r), y: ys.y(p[1], r)) }
        for (name, ends, color, shifted) in lines {
            var path = Path(); path.move(to: pt(ends[0])); path.addLine(to: pt(ends[1]))
            shifted ? dash(&ctx, path, color, width: 2.5) : ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            label(&ctx, name, at: pt(ends[1]).applying(.init(translationX: 4, y: 0)), anchor: .leading, color: color, bold: true)
        }
        // Equilibria where a demand line meets a supply line.
        let demands = lines.filter { $0.0.hasPrefix("D") }.map(\.1)
        let supplies = lines.filter { $0.0.hasPrefix("S") }.map(\.1)
        for d in demands {
            for s in supplies {
                if let q = Self.intersection(d, s) {
                    let p = pt(q)
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x - 4, y: p.y - 4, width: 8, height: 8)), with: .color(Palette.emphasis))
                }
            }
        }
    }

    static func intersection(_ a: [[Double]], _ b: [[Double]]) -> [Double]? {
        let (x1, y1, x2, y2) = (a[0][0], a[0][1], a[1][0], a[1][1])
        let (x3, y3, x4, y4) = (b[0][0], b[0][1], b[1][0], b[1][1])
        let den = (x1 - x2) * (y3 - y4) - (y1 - y2) * (x3 - x4)
        guard abs(den) > 1e-9 else { return nil }
        let px = ((x1 * y2 - y1 * x2) * (x3 - x4) - (x1 - x2) * (x3 * y4 - y3 * x4)) / den
        let py = ((x1 * y2 - y1 * x2) * (y3 - y4) - (y1 - y2) * (x3 * y4 - y3 * x4)) / den
        return [px, py]
    }
}

// MARK: - Table and legend

private struct FigureTable: View {
    let columns: [String]
    let rows: [[String]]

    var body: some View {
        VStack(spacing: 0) {
            row(columns, header: true)
            ForEach(rows.indices, id: \.self) { i in
                Divider().overlay(Palette.stroke)
                row(rows[i], header: false)
            }
        }
    }

    private func row(_ cells: [String], header: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            ForEach(cells.indices, id: \.self) { i in
                Text(cells[i])
                    .font(header ? .appCaptionBold : .appCaption)
                    .foregroundStyle(header ? Palette.textSecondary : Palette.textPrimary)
                    .monospacedDigit()
                    .frame(maxWidth: .infinity, alignment: i == 0 ? .leading : .trailing)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 6)
    }
}

private struct FigureLegend: View {
    struct Item: Hashable {
        let name: String
        let color: Color
        let dashed: Bool
    }
    let items: [Item]

    var body: some View {
        HStack(spacing: 14) {
            ForEach(items, id: \.self) { item in
                HStack(spacing: 5) {
                    Canvas { ctx, size in
                        var p = Path()
                        p.move(to: CGPoint(x: 0, y: size.height / 2))
                        p.addLine(to: CGPoint(x: size.width, y: size.height / 2))
                        ctx.stroke(p, with: .color(item.color),
                                   style: StrokeStyle(lineWidth: 2, dash: item.dashed ? [4, 3] : []))
                    }
                    .frame(width: 16, height: 8)
                    Text(item.name)
                        .font(.appCaption)
                        .foregroundStyle(Palette.textSecondary)
                }
            }
        }
    }
}
