//
//  ConceptPlaygrounds.swift
//  LCVI DECA Study App
//
//  Small things to play with on a concept feed card: drag the units sold and
//  watch a loss turn into a profit, drag a price and watch buyers leave, sell
//  tins off a shelf and watch which costs get counted. Asked for so the feed's
//  motion involves the student and teaches rather than decorates, and only for
//  concepts where changing a number and seeing what follows is the idea.
//  Every other concept keeps its diagram, and the full page always shows the
//  diagram.
//
//  The figures are worked examples written for these cards, not the page's
//  own example, and the feed is the only place they appear, so the leak rule
//  never reads them. Every sum is plain arithmetic in the view, so what a
//  student sees is always what the numbers give.
//
//  The controls are drawn here rather than taken from the system (§2.6). A
//  drag on a slider holds the feed's pager still (`FeedDragLock`), so moving a
//  slider never turns the page.
//

import SwiftUI

enum ConceptPlaygrounds {
    static let ids: Set<String> = [
        "break-even", "compound-interest", "elasticity", "supply-demand", "markup",
        "credit-utilization", "deductible", "inflation", "diversification", "fifo",
        "amortization", "marginal-tax", "present-value",
    ]

    static func has(_ id: String) -> Bool { ids.contains(id) }

    @ViewBuilder
    static func view(for id: String) -> some View {
        switch id {
        case "break-even": BreakEvenPlayground()
        case "compound-interest": CompoundPlayground()
        case "elasticity": ElasticityPlayground()
        case "supply-demand": SupplyDemandPlayground()
        case "markup": MarkupPlayground()
        case "credit-utilization": UtilizationPlayground()
        case "deductible": DeductiblePlayground()
        case "inflation": InflationPlayground()
        case "diversification": DiversificationPlayground()
        case "fifo": FIFOPlayground()
        case "amortization": AmortizationPlayground()
        case "marginal-tax": MarginalTaxPlayground()
        case "present-value": PresentValuePlayground()
        default: EmptyView()
        }
    }
}

// MARK: - Holding the pager still

private struct FeedDragLockKey: EnvironmentKey {
    static let defaultValue: Binding<Bool>? = nil
}

extension EnvironmentValues {
    /// Set while a playground control is being dragged, so the feed's pager
    /// ignores the same touch.
    var feedDragLock: Binding<Bool>? {
        get { self[FeedDragLockKey.self] }
        set { self[FeedDragLockKey.self] = newValue }
    }
}

// MARK: - Shared pieces

private func money(_ value: Double) -> String {
    let rounded = Int(value.rounded())
    return (rounded < 0 ? "-$" : "$") + abs(rounded).formatted()
}

private func cents(_ value: Double) -> String {
    "$" + value.formatted(.number.precision(.fractionLength(2)))
}

private func percent(_ value: Double) -> String {
    "\(Int((value * 100).rounded()))%"
}

/// How tall a playground's picture is, from the height of the screen, so a
/// card fits on an iPhone 8 without scrolling.
private struct PlaygroundHeight {
    static var visual: CGFloat {
        let h = UIScreen.main.bounds.height
        return h >= 800 ? 160 : (h >= 700 ? 132 : 110)
    }
}

/// The frame every playground shares: a prompt, the picture, the sentence
/// that says what the numbers mean, then the controls.
private struct Playground<Visual: View, Controls: View>: View {
    let prompt: String
    let readout: String
    @ViewBuilder var visual: Visual
    @ViewBuilder var controls: Controls

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "hand.draw.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .decorative()
                Text(prompt)
                    .font(.appCaptionBold)
            }
            .foregroundStyle(Palette.accent)
            visual
                .frame(height: PlaygroundHeight.visual)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
            Text(readout)
                .font(Font.custom(AppType.medium, size: 16, relativeTo: .callout))
                .foregroundStyle(Palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                // Room for three lines, so the card does not jump as the
                // sentence changes length under a finger.
                .frame(minHeight: 64, alignment: .topLeading)
                .accessibilityAddTraits(.updatesFrequently)
            controls
        }
    }
}

/// A slider drawn from shapes: a track, a filled part and a thumb, with the
/// value printed above. Dragging anywhere on it moves the thumb there; each
/// step clicks.
struct PlaygroundSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let text: (Double) -> String
    var onRelease: (() -> Void)?

    @Environment(\.feedDragLock) private var lock

    private static let thumb: CGFloat = 28

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Text(title)
                    .font(.appCaptionBold)
                    .foregroundStyle(Palette.textSecondary)
                Spacer()
                Text(text(value))
                    .font(.numeric(15, weight: .semibold))
                    .foregroundStyle(Palette.textPrimary)
                    .monospacedDigit()
            }
            GeometryReader { geo in
                let travel = max(1, geo.size.width - Self.thumb)
                let f = CGFloat((value - range.lowerBound) / (range.upperBound - range.lowerBound))
                ZStack(alignment: .leading) {
                    Capsule().fill(Palette.cardSunken).frame(height: 8)
                    Capsule().fill(Palette.accent).frame(width: Self.thumb / 2 + travel * f, height: 8)
                    Circle()
                        .fill(Palette.cardRaised)
                        .overlay(Circle().strokeBorder(Palette.accent, lineWidth: 3))
                        .frame(width: Self.thumb, height: Self.thumb)
                        .shadow(color: Palette.shadow.opacity(0.18), radius: 4, y: 2)
                        .offset(x: travel * f)
                }
                .frame(height: 36)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { g in
                        lock?.wrappedValue = true
                        let u = min(1, max(0, (g.location.x - Self.thumb / 2) / travel))
                        let raw = range.lowerBound + Double(u) * (range.upperBound - range.lowerBound)
                        let stepped = (raw / step).rounded() * step
                        let clamped = min(range.upperBound, max(range.lowerBound, stepped))
                        if clamped != value {
                            Haptics.select()
                            value = clamped
                        }
                    }
                    .onEnded { _ in
                        // Released a beat later, so the pager does not read
                        // the end of this drag as a swipe of its own.
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { lock?.wrappedValue = false }
                        onRelease?()
                    })
            }
            .frame(height: 36)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(text(value))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: value = min(range.upperBound, value + step)
            case .decrement: value = max(range.lowerBound, value - step)
            @unknown default: break
            }
            onRelease?()
        }
    }
}

/// A plain action under a playground's picture.
private struct PlaygroundButton: View {
    let title: String
    let symbol: String
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Label(title, systemImage: symbol)
                .font(.appBodyMedium)
                .foregroundStyle(Palette.accent)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Capsule().fill(Palette.accentSoft))
        }
        .buttonStyle(PressableButtonStyle(haptic: false))
    }
}

/// Text drawn into a `Canvas` at a point, in the app's face.
private func label(_ ctx: inout GraphicsContext, _ text: String, at point: CGPoint,
                   color: Color = Palette.textSecondary, size: CGFloat = 11,
                   anchor: UnitPoint = .center) {
    ctx.draw(Text(text).font(.custom(AppType.semibold, size: size)).foregroundColor(color),
             at: point, anchor: anchor)
}

// MARK: - Break-even

/// Drag the units sold; the gap between revenue and costs turns from loss to
/// profit at the break-even point.
private struct BreakEvenPlayground: View {
    @State private var units: Double = 120
    private let price = 25.0, perUnit = 10.0, fixed = 3000.0
    private let maxUnits = 400.0, maxDollars = 10000.0

    private var profit: Double { (price - perUnit) * units - fixed }

    private var readout: String {
        let n = Int(units)
        if profit < 0 { return "Sell \(n) and you lose \(money(-profit)). Each one sells for $25 and costs $10 to make, and rent and wages are $3,000." }
        if profit == 0 { return "Sell \(n) and you break even: the sales cover every cost, with nothing left over." }
        return "Sell \(n) and you make \(money(profit)) profit. Every unit past 200 adds $15."
    }

    var body: some View {
        Playground(prompt: "Drag the units sold", readout: readout) {
            Canvas { ctx, size in
                let plot = CGRect(x: 0, y: 14, width: size.width, height: size.height - 28)
                func p(_ u: Double, _ d: Double) -> CGPoint {
                    CGPoint(x: plot.minX + plot.width * u / maxUnits, y: plot.maxY - plot.height * d / maxDollars)
                }
                func revenue(_ u: Double) -> Double { price * u }
                func cost(_ u: Double) -> Double { fixed + perUnit * u }
                // The gap between the lines up to the units sold: red where
                // costs are higher, green where sales are.
                let split = fixed / (price - perUnit)
                func band(_ from: Double, _ to: Double, _ color: Color) {
                    guard to > from else { return }
                    var shape = Path()
                    shape.move(to: p(from, revenue(from)))
                    shape.addLine(to: p(to, revenue(to)))
                    shape.addLine(to: p(to, cost(to)))
                    shape.addLine(to: p(from, cost(from)))
                    shape.closeSubpath()
                    ctx.fill(shape, with: .color(color.opacity(0.22)))
                }
                band(0, min(units, split), Palette.danger)
                band(split, max(split, units), Palette.success)

                var base = Path()
                base.move(to: CGPoint(x: plot.minX, y: plot.maxY))
                base.addLine(to: CGPoint(x: plot.maxX, y: plot.maxY))
                ctx.stroke(base, with: .color(Palette.stroke), lineWidth: 1)
                var rev = Path(); rev.move(to: p(0, 0)); rev.addLine(to: p(maxUnits, revenue(maxUnits)))
                var cst = Path(); cst.move(to: p(0, fixed)); cst.addLine(to: p(maxUnits, cost(maxUnits)))
                ctx.stroke(rev, with: .color(Palette.accent), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                ctx.stroke(cst, with: .color(Palette.textPrimary), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                label(&ctx, "Sales", at: CGPoint(x: plot.maxX - 34, y: p(maxUnits - 50, revenue(maxUnits - 50)).y - 8), color: Palette.accent, anchor: .trailing)
                label(&ctx, "Costs", at: CGPoint(x: plot.maxX - 4, y: p(maxUnits, cost(maxUnits)).y + 14), color: Palette.textPrimary, anchor: .trailing)
                let be = p(split, revenue(split))
                ctx.fill(Path(ellipseIn: CGRect(x: be.x - 4, y: be.y - 4, width: 8, height: 8)), with: .color(Palette.textSecondary))
                label(&ctx, "Break-even", at: CGPoint(x: be.x - 6, y: be.y - 10), anchor: .trailing)

                var now = Path()
                let x = p(units, 0).x
                now.move(to: CGPoint(x: x, y: plot.minY))
                now.addLine(to: CGPoint(x: x, y: plot.maxY))
                ctx.stroke(now, with: .color(Palette.textSecondary), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                for point in [p(units, revenue(units)), p(units, cost(units))] {
                    ctx.fill(Path(ellipseIn: CGRect(x: point.x - 5, y: point.y - 5, width: 10, height: 10)), with: .color(Palette.canvas))
                    ctx.stroke(Path(ellipseIn: CGRect(x: point.x - 5, y: point.y - 5, width: 10, height: 10)), with: .color(Palette.textPrimary), lineWidth: 2)
                }
            }
        } controls: {
            PlaygroundSlider(title: "Units sold", value: $units, range: 0...maxUnits, step: 10) { "\(Int($0))" }
        }
    }
}

// MARK: - Compound interest

/// Drag the years; the compound line pulls away from the simple one.
private struct CompoundPlayground: View {
    @State private var years: Double = 10
    @State private var rate = 6

    private var r: Double { Double(rate) / 100 }
    private func compound(_ t: Double) -> Double { 1000 * pow(1 + r, t) }
    private func simple(_ t: Double) -> Double { 1000 * (1 + r * t) }

    private var readout: String {
        let t = Int(years)
        guard t > 0 else { return "$1,000 at \(rate)% a year. Drag the years to watch it grow." }
        let c = compound(years), s = simple(years)
        return "After \(t) year\(t == 1 ? "" : "s"): \(money(c)) compounded, \(money(s)) with simple interest. The extra \(money(c - s)) is interest earned on interest."
    }

    var body: some View {
        Playground(prompt: "Drag the years", readout: readout) {
            Canvas { ctx, size in
                let plot = CGRect(x: 0, y: 8, width: size.width, height: size.height - 16)
                let top = compound(40)
                func p(_ t: Double, _ v: Double) -> CGPoint {
                    CGPoint(x: plot.minX + plot.width * t / 40, y: plot.maxY - plot.height * v / top)
                }
                func line(_ f: (Double) -> Double, to end: Double) -> Path {
                    var path = Path()
                    path.move(to: p(0, f(0)))
                    var t = 0.0
                    while t < end { t = min(end, t + 0.5); path.addLine(to: p(t, f(t))) }
                    return path
                }
                var base = Path()
                base.move(to: CGPoint(x: plot.minX, y: plot.maxY)); base.addLine(to: CGPoint(x: plot.maxX, y: plot.maxY))
                ctx.stroke(base, with: .color(Palette.stroke), lineWidth: 1)
                ctx.stroke(line(compound, to: 40), with: .color(Palette.accent.opacity(0.18)), lineWidth: 2)
                ctx.stroke(line(simple, to: 40), with: .color(Palette.textSecondary.opacity(0.2)), lineWidth: 2)
                ctx.stroke(line(simple, to: years), with: .color(Palette.textSecondary), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                ctx.stroke(line(compound, to: years), with: .color(Palette.accent), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                let c = p(years, compound(years)), s = p(years, simple(years))
                for (point, color) in [(c, Palette.accent), (s, Palette.textSecondary)] {
                    ctx.fill(Path(ellipseIn: CGRect(x: point.x - 5, y: point.y - 5, width: 10, height: 10)), with: .color(color))
                }
                label(&ctx, "Compound", at: CGPoint(x: plot.minX + 4, y: plot.minY + 6), color: Palette.accent, anchor: .leading)
                label(&ctx, "Simple", at: CGPoint(x: plot.minX + 4, y: plot.minY + 22), color: Palette.textSecondary, anchor: .leading)
            }
        } controls: {
            AppSegmentedPicker("Rate", selection: $rate, options: [3, 6, 9]) { "\($0)% a year" }
            PlaygroundSlider(title: "Years", value: $years, range: 0...40, step: 1) { "\(Int($0))" }
        }
    }
}

// MARK: - Elasticity

/// Drag the price change; snack buyers walk away, medicine buyers do not.
private struct ElasticityPlayground: View {
    enum Good: String, CaseIterable { case snack = "A snack", medicine = "A medicine" }
    @State private var good = Good.snack
    @State private var change: Double = 10

    private var e: Double { good == .snack ? -2 : -0.3 }
    private var units: Double { e * change / 100 }
    private var revenue: Double { (1 + change / 100) * (1 + units) - 1 }

    private var readout: String {
        guard change != 0 else { return "Drag the price up or down and watch how many are bought." }
        let up = change > 0
        let what = good == .snack ? "snack" : "medicine"
        let kind = good == .snack
            ? "Demand is elastic: buyers react strongly."
            : "Demand is inelastic: people still need it."
        return "Price \(up ? "up" : "down") \(Int(abs(change)))%: \(what) sales \(units < 0 ? "fall" : "rise") about \(percent(abs(units))), so revenue \(revenue < 0 ? "falls" : "rises") about \(percent(abs(revenue))). \(kind)"
    }

    var body: some View {
        Playground(prompt: "Drag the price change", readout: readout) {
            GeometryReader { geo in
                let h = geo.size.height - 22
                HStack(alignment: .bottom, spacing: 18) {
                    bar("Price", 1 + change / 100, Palette.accent, h)
                    bar("Units sold", 1 + units, Palette.textPrimary, h)
                    bar("Revenue", 1 + revenue, revenue < 0 ? Palette.danger : Palette.success, h)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .overlay(alignment: .bottom) {
                    // Where each bar stood before the change.
                    HStack(spacing: 6) {
                        Text("Before")
                            .font(.appSans(11, weight: .semibold))
                            .foregroundStyle(Palette.textSecondary)
                        Rectangle()
                            .fill(Palette.textSecondary.opacity(0.5))
                            .frame(height: 1)
                    }
                    .padding(.bottom, 22 + h * 100 / 150 - 7)
                }
            }
            .animation(Motion.snappy, value: change)
            .animation(Motion.snappy, value: good)
        } controls: {
            AppSegmentedPicker("Product", selection: $good, options: Good.allCases) { $0.rawValue }
            PlaygroundSlider(title: "Price change", value: $change, range: -20...20, step: 5) {
                $0 == 0 ? "0%" : ($0 > 0 ? "+" : "") + "\(Int($0))%"
            }
        }
    }

    /// A bar against the old level of 100, drawn on a scale of 150.
    private func bar(_ title: String, _ level: Double, _ color: Color, _ height: CGFloat) -> some View {
        VStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(color)
                .frame(width: 46, height: max(2, height * CGFloat(level * 100 / 150)))
            Text(title)
                .font(.appSans(11, weight: .semibold))
                .foregroundStyle(Palette.textSecondary)
                .frame(height: 16)
        }
    }
}

// MARK: - Supply and demand

/// Drag the price away from where buyers and sellers agree; let go and the
/// market walks it back.
private struct SupplyDemandPlayground: View {
    @State private var price: Double = 3
    @State private var settling: Task<Void, Never>?

    private var demanded: Double { 100 - 10 * price }
    private var supplied: Double { 10 * price }

    private var readout: String {
        let at = cents(price).replacingOccurrences(of: ".00", with: "")
        if price < 5 {
            return "At \(at), buyers want \(Int(demanded)) but sellers offer only \(Int(supplied)). The shortage pushes the price up."
        }
        if price > 5 {
            return "At \(at), sellers offer \(Int(supplied)) but buyers want only \(Int(demanded)). The surplus pushes the price down."
        }
        return "At $5, buyers want 50 and sellers offer 50. That is the equilibrium price, where the market settles."
    }

    var body: some View {
        Playground(prompt: "Drag the price, then let go", readout: readout) {
            Canvas { ctx, size in
                let plot = CGRect(x: 0, y: 6, width: size.width, height: size.height - 12)
                func p(_ q: Double, _ pr: Double) -> CGPoint {
                    CGPoint(x: plot.minX + plot.width * q / 100, y: plot.maxY - plot.height * pr / 10)
                }
                var demand = Path(); demand.move(to: p(0, 10)); demand.addLine(to: p(100, 0))
                var supply = Path(); supply.move(to: p(0, 0)); supply.addLine(to: p(100, 10))
                ctx.stroke(demand, with: .color(Palette.accent), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                ctx.stroke(supply, with: .color(Palette.textPrimary), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                label(&ctx, "Buyers", at: CGPoint(x: plot.minX + 2, y: p(0, 10).y + 26), color: Palette.accent, anchor: .leading)
                label(&ctx, "Sellers", at: CGPoint(x: plot.maxX - 2, y: p(100, 10).y + 26), color: Palette.textPrimary, anchor: .trailing)

                let a = p(min(demanded, supplied), price), b = p(max(demanded, supplied), price)
                var level = Path(); level.move(to: CGPoint(x: plot.minX, y: a.y)); level.addLine(to: CGPoint(x: plot.maxX, y: a.y))
                ctx.stroke(level, with: .color(Palette.textSecondary.opacity(0.5)), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                if price != 5 {
                    var gap = Path(); gap.move(to: a); gap.addLine(to: b)
                    let color = price < 5 ? Palette.danger : Palette.emphasis
                    ctx.stroke(gap, with: .color(color), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    label(&ctx, price < 5 ? "Shortage" : "Surplus", at: CGPoint(x: (a.x + b.x) / 2, y: a.y + (price < 5 ? 14 : -12)), color: color)
                }
                for point in [p(demanded, price), p(supplied, price)] {
                    ctx.fill(Path(ellipseIn: CGRect(x: point.x - 5, y: point.y - 5, width: 10, height: 10)), with: .color(Palette.canvas))
                    ctx.stroke(Path(ellipseIn: CGRect(x: point.x - 5, y: point.y - 5, width: 10, height: 10)), with: .color(Palette.textPrimary), lineWidth: 2)
                }
            }
        } controls: {
            PlaygroundSlider(title: "Price", value: $price, range: 1...9, step: 0.5,
                             text: { cents($0) }, onRelease: settle)
        }
        .onDisappear { settling?.cancel() }
    }

    /// The market's pull: a step toward $5 every fifth of a second.
    private func settle() {
        settling?.cancel()
        settling = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 450_000_000)
            while !Task.isCancelled, price != 5 {
                price += price < 5 ? 0.5 : -0.5
                Haptics.select()
                try? await Task.sleep(nanoseconds: 220_000_000)
            }
        }
    }
}

// MARK: - Markup

/// Drag the price; the same profit is a bigger share of the cost than of the
/// price.
private struct MarkupPlayground: View {
    @State private var price: Double = 60
    private let cost = 40.0

    private var profit: Double { price - cost }

    private var readout: String {
        guard profit > 0 else { return "At $40 the price only covers the cost. Drag it up to add a markup." }
        return "Selling at \(money(price)) adds \(money(profit)). That is a \(percent(profit / cost)) markup on the $40 cost, but only a \(percent(profit / price)) margin on the price."
    }

    var body: some View {
        Playground(prompt: "Drag the selling price", readout: readout) {
            GeometryReader { geo in
                let w = geo.size.width
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 2) {
                        segment("Cost $40", Palette.textSecondary.opacity(0.35), Palette.textPrimary, w * CGFloat(cost / 100))
                        segment(profit > 0 ? "+\(money(profit))" : "", Palette.accent, Palette.canvas, w * CGFloat(profit / 100))
                    }
                    .frame(height: 40)
                    .animation(Motion.snappy, value: price)
                    HStack(spacing: 12) {
                        figure("Markup", profit / cost, "of the cost")
                        figure("Margin", profit / price, "of the price")
                    }
                }
            }
        } controls: {
            PlaygroundSlider(title: "Selling price", value: $price, range: 40...100, step: 5) { money($0) }
        }
    }

    private func segment(_ text: String, _ color: Color, _ ink: Color, _ width: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(color)
            .frame(width: max(0, width))
            .overlay(Text(text).font(.appSans(12, weight: .semibold)).foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 4))
    }

    private func figure(_ title: String, _ value: Double, _ of: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.appCaptionBold).foregroundStyle(Palette.textSecondary)
            Text(percent(value)).font(.numeric(26, weight: .bold)).foregroundStyle(Palette.textPrimary).monospacedDigit()
            Text(of).font(.appCaption).foregroundStyle(Palette.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Palette.cardSunken))
    }
}

// MARK: - Credit utilization

/// Drag the balance against a $2,000 limit and see the share used.
private struct UtilizationPlayground: View {
    @State private var balance: Double = 400
    private let limit = 2000.0

    private var share: Double { balance / limit }

    private var readout: String {
        let used = "\(money(balance)) of a $2,000 limit is \(percent(share)) used."
        return share <= 0.3
            ? "\(used) Staying under about 30% looks careful to lenders."
            : "\(used) Using this much of your limit can lower your credit score."
    }

    var body: some View {
        Playground(prompt: "Drag the card balance", readout: readout) {
            GeometryReader { geo in
                let w = geo.size.width
                VStack(alignment: .leading, spacing: 10) {
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Palette.cardSunken)
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(share <= 0.3 ? Palette.success : Palette.danger)
                            .frame(width: max(12, w * CGFloat(share)))
                        Rectangle()
                            .fill(Palette.textPrimary)
                            .frame(width: 2)
                            .offset(x: w * 0.3)
                    }
                    .frame(height: 44)
                    .animation(Motion.snappy, value: balance)
                    ZStack(alignment: .leading) {
                        Text("$0")
                        Text("30%").font(.appCaptionBold).foregroundStyle(Palette.textPrimary).offset(x: w * 0.3 - 12)
                        Text("Limit $2,000").frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .font(.appCaption)
                    .foregroundStyle(Palette.textSecondary)
                    Text(percent(share))
                        .font(.numeric(34, weight: .bold))
                        .foregroundStyle(share <= 0.3 ? Palette.success : Palette.danger)
                        .monospacedDigit()
                }
            }
        } controls: {
            PlaygroundSlider(title: "Balance", value: $balance, range: 0...limit, step: 50) { money($0) }
        }
    }
}

// MARK: - Deductible

/// Drag the size of the claim; you pay up to the deductible and insurance
/// pays the rest.
private struct DeductiblePlayground: View {
    @State private var claim: Double = 3000
    @State private var deductible = 500

    private var you: Double { min(claim, Double(deductible)) }
    private var insurer: Double { max(0, claim - Double(deductible)) }

    private var readout: String {
        guard claim > 0 else { return "Drag the size of the claim." }
        if insurer == 0 {
            return "A \(money(claim)) claim is under your \(money(Double(deductible))) deductible, so you pay all of it."
        }
        return "A \(money(claim)) claim: you pay the first \(money(you)) and insurance pays \(money(insurer))."
    }

    var body: some View {
        Playground(prompt: "Drag the size of the claim", readout: readout) {
            GeometryReader { geo in
                let w = geo.size.width
                let scale = w / 5000
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 2) {
                        piece("You", Palette.accent, CGFloat(you) * scale)
                        piece("Insurance", Palette.success, CGFloat(insurer) * scale)
                    }
                    .frame(height: 48)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .animation(Motion.snappy, value: claim)
                    .animation(Motion.snappy, value: deductible)
                    HStack(spacing: 12) {
                        amount("You pay", you, Palette.accent)
                        amount("Insurance pays", insurer, Palette.success)
                    }
                }
            }
        } controls: {
            AppSegmentedPicker("Deductible", selection: $deductible, options: [500, 1000]) { "\(money(Double($0))) deductible" }
            PlaygroundSlider(title: "Claim", value: $claim, range: 0...5000, step: 100) { money($0) }
        }
    }

    private func piece(_ title: String, _ color: Color, _ width: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(color)
            .frame(width: max(0, width))
            .overlay(Text(width > 60 ? title : "").font(.appSans(12, weight: .semibold)).foregroundStyle(Palette.canvas))
    }

    private func amount(_ title: String, _ value: Double, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.appCaptionBold).foregroundStyle(Palette.textSecondary)
            Text(money(value)).font(.numeric(26, weight: .bold)).foregroundStyle(color).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Inflation

/// Drag the years; the same $100 buys fewer $5 items.
private struct InflationPlayground: View {
    @State private var years: Double = 0
    @State private var rate = 3

    private var price: Double { 5 * pow(1 + Double(rate) / 100, years) }
    private var items: Int { min(20, Int(100 / price)) }

    private var readout: String {
        guard years > 0 else { return "Today $100 buys 20 items at $5 each. Drag the years forward." }
        let t = Int(years)
        return "In \(t) year\(t == 1 ? "" : "s") at \(rate)% a year, a $5 item costs \(cents(price)), so $100 buys \(items) instead of 20."
    }

    var body: some View {
        Playground(prompt: "Drag the years forward", readout: readout) {
            VStack(spacing: 10) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 10), spacing: 10) {
                    ForEach(0..<20, id: \.self) { i in
                        Image(systemName: i < items ? "bag.fill" : "bag")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(i < items ? Palette.accent : Palette.textSecondary.opacity(0.35))
                            .scaleEffect(i < items ? 1 : 0.82)
                    }
                }
                .animation(Motion.snappy, value: items)
                HStack {
                    Text("$100 buys").font(.appCaptionBold).foregroundStyle(Palette.textSecondary)
                    Text("\(items)").font(.numeric(26, weight: .bold)).foregroundStyle(Palette.textPrimary).monospacedDigit()
                    Spacer()
                    Text("Price \(cents(price))").font(.numeric(15, weight: .semibold)).foregroundStyle(Palette.danger).monospacedDigit()
                }
            }
        } controls: {
            AppSegmentedPicker("Inflation", selection: $rate, options: [2, 3, 5]) { "\($0)% a year" }
            PlaygroundSlider(title: "Years from now", value: $years, range: 0...30, step: 1) { "\(Int($0))" }
        }
    }
}

// MARK: - Diversification

/// Choose how many companies $10,000 is spread across, then let one fail.
private struct DiversificationPlayground: View {
    @State private var count: Double = 4
    @State private var failed = false

    private var n: Int { Int(count) }
    private var each: Double { 10000 / Double(n) }

    private var readout: String {
        guard failed else {
            return "$10,000 spread across \(n) compan\(n == 1 ? "y" : "ies"), \(money(each)) in each. Then see what one failure costs."
        }
        if n == 1 { return "With everything in one company, its failure takes all $10,000." }
        return "One failure takes \(money(each)), \(percent(1 / Double(n))) of the total. The other \(n - 1) still hold \(money(10000 - each))."
    }

    var body: some View {
        Playground(prompt: "Drag, then tap to let one fail", readout: readout) {
            VStack(spacing: 10) {
                HStack(spacing: 4) {
                    ForEach(0..<n, id: \.self) { i in
                        let lost = failed && i == 0
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(lost ? Palette.danger.opacity(0.25) : Palette.accent)
                            .overlay(
                                Image(systemName: lost ? "xmark" : "building.2.fill")
                                    .font(.system(size: n > 6 ? 13 : 18, weight: .bold))
                                    .foregroundStyle(lost ? Palette.danger : Palette.canvas)
                            )
                            .scaleEffect(lost ? 0.86 : 1)
                            .offset(y: lost ? 8 : 0)
                            .rotationEffect(.degrees(lost ? -8 : 0))
                    }
                }
                .frame(height: 62)
                .padding(.bottom, 10)
                .animation(Motion.bouncy, value: failed)
                .animation(Motion.snappy, value: n)
                HStack {
                    Text("Left").font(.appCaptionBold).foregroundStyle(Palette.textSecondary)
                    Text(money(failed ? 10000 - each : 10000))
                        .font(.numeric(26, weight: .bold))
                        .foregroundStyle(failed ? (n == 1 ? Palette.danger : Palette.textPrimary) : Palette.textPrimary)
                        .monospacedDigit()
                    Spacer()
                }
            }
        } controls: {
            PlaygroundSlider(title: "Companies", value: $count, range: 1...10, step: 1, text: { "\(Int($0))" },
                             onRelease: { failed = false })
            PlaygroundButton(title: failed ? "Start again" : "Let one company fail",
                             symbol: failed ? "arrow.counterclockwise" : "bolt.fill") {
                if !failed { Haptics.impact(.rigid, intensity: 0.8) }
                failed.toggle()
            }
        }
    }
}

// MARK: - FIFO

/// Sell tins off the shelf one at a time; the oldest go first, and their
/// cost is what gets counted.
private struct FIFOPlayground: View {
    private struct Tin: Identifiable, Equatable {
        let id: Int
        let month: String
        let cost: Int
    }

    private static let stock: [Tin] = [
        Tin(id: 0, month: "Jan", cost: 4), Tin(id: 1, month: "Jan", cost: 4),
        Tin(id: 2, month: "Feb", cost: 5), Tin(id: 3, month: "Feb", cost: 5),
        Tin(id: 4, month: "Mar", cost: 6), Tin(id: 5, month: "Mar", cost: 6),
    ]

    @State private var sold: [Tin] = []

    private var shelf: [Tin] { Self.stock.filter { !sold.contains($0) } }

    private var readout: String {
        guard !sold.isEmpty else {
            return "Older tins cost less: $4 in January, rising to $6 by March. Sell some and see which costs count."
        }
        let costs = sold.map { "$\($0.cost)" }.joined(separator: " + ")
        let total = sold.reduce(0) { $0 + $1.cost }
        return "Sold \(sold.count): counted at \(costs) = $\(total). FIFO counts the oldest tins first, so the shelf keeps the newest."
    }

    var body: some View {
        Playground(prompt: "Tap to sell a tin", readout: readout) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 6) {
                    Text("Shelf").font(.appCaptionBold).foregroundStyle(Palette.textSecondary).frame(width: 40, alignment: .leading)
                    // Newest on the left, so the oldest sits by the till.
                    ForEach(shelf.reversed()) { tin($0, faded: false) }
                    Spacer(minLength: 0)
                }
                .frame(height: 44)
                HStack(spacing: 6) {
                    Text("Sold").font(.appCaptionBold).foregroundStyle(Palette.textSecondary).frame(width: 40, alignment: .leading)
                    ForEach(sold) { tin($0, faded: true) }
                    Spacer(minLength: 0)
                }
                .frame(height: 44)
            }
            .animation(Motion.bouncy, value: sold)
        } controls: {
            PlaygroundButton(title: shelf.isEmpty ? "Restock" : "Sell a tin",
                             symbol: shelf.isEmpty ? "arrow.counterclockwise" : "cart.fill") {
                if let oldest = shelf.first { sold.append(oldest) } else { sold = [] }
            }
        }
    }

    private func tin(_ tin: Tin, faded: Bool) -> some View {
        VStack(spacing: 1) {
            Text(tin.month).font(.appSans(11, weight: .semibold))
            Text("$\(tin.cost)").font(.numeric(15, weight: .bold))
        }
        .foregroundStyle(faded ? Palette.textSecondary : Palette.canvas)
        .frame(width: 36, height: 44)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous)
            .fill(faded ? Palette.cardSunken : tinColor(tin)))
        .transition(.scale.combined(with: .opacity))
    }

    /// Each month a step darker, so age reads as well as the label.
    private func tinColor(_ tin: Tin) -> Color {
        switch tin.cost {
        case 4: return Palette.accent.opacity(0.55)
        case 5: return Palette.accent.opacity(0.78)
        default: return Palette.accent
        }
    }
}

// MARK: - Amortization

/// Drag through 60 loan payments; the interest share shrinks as the balance
/// falls.
private struct AmortizationPlayground: View {
    @State private var payment: Double = 1

    private static let principal = 20000.0
    private static let monthly = 0.06 / 12
    private static let count = 60
    private static let installment = principal * monthly / (1 - pow(1 + monthly, -Double(count)))

    /// Interest and principal in each payment, and the balance after it.
    private static let schedule: [(interest: Double, principal: Double, balance: Double)] = {
        var rows: [(Double, Double, Double)] = []
        var balance = principal
        for _ in 0..<count {
            let interest = balance * monthly
            let paid = installment - interest
            balance = max(0, balance - paid)
            rows.append((interest, paid, balance))
        }
        return rows
    }()

    private var row: (interest: Double, principal: Double, balance: Double) { Self.schedule[Int(payment) - 1] }

    private var readout: String {
        "Payment \(Int(payment)) of 60, \(money(Self.installment)) a month: \(money(row.interest)) is interest and \(money(row.principal)) pays down the loan. \(money(row.balance)) is left."
    }

    var body: some View {
        Playground(prompt: "Drag through the payments", readout: readout) {
            VStack(alignment: .leading, spacing: 8) {
                Canvas { ctx, size in
                    let gap: CGFloat = 1.5
                    let w = (size.width - gap * CGFloat(Self.count - 1)) / CGFloat(Self.count)
                    for (i, r) in Self.schedule.enumerated() {
                        let x = CGFloat(i) * (w + gap)
                        let interestHeight = size.height * CGFloat(r.interest / Self.installment)
                        let current = i == Int(payment) - 1
                        ctx.fill(Path(CGRect(x: x, y: 0, width: w, height: interestHeight)),
                                 with: .color(Palette.danger.opacity(current ? 0.9 : 0.35)))
                        ctx.fill(Path(CGRect(x: x, y: interestHeight, width: w, height: size.height - interestHeight)),
                                 with: .color(Palette.accent.opacity(current ? 1 : 0.35)))
                    }
                }
                HStack(spacing: 14) {
                    key("Interest", Palette.danger)
                    key("Paying down the loan", Palette.accent)
                }
            }
        } controls: {
            PlaygroundSlider(title: "Payment", value: $payment, range: 1...60, step: 1) { "\(Int($0)) of 60" }
        }
    }

    private func key(_ title: String, _ color: Color) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 10, height: 10)
            Text(title).font(.appCaption).foregroundStyle(Palette.textSecondary)
        }
    }
}

// MARK: - Marginal tax

/// Drag the income across example brackets; the last dollar is taxed at the
/// top rate reached, the average stays lower.
private struct MarginalTaxPlayground: View {
    @State private var income: Double = 60000

    /// Example brackets for the card, not any real government's rates.
    private static let brackets: [(upTo: Double, rate: Double)] = [(40000, 0.10), (80000, 0.20), (120000, 0.30)]

    private var tax: Double {
        var owed = 0.0, lower = 0.0
        for b in Self.brackets {
            owed += max(0, min(income, b.upTo) - lower) * b.rate
            lower = b.upTo
        }
        return owed
    }

    private var marginal: Double {
        Self.brackets.first { income <= $0.upTo }?.rate ?? 0.30
    }

    private var readout: String {
        guard income > 0 else { return "Drag the income across the brackets." }
        return "At \(money(income)) your next dollar is taxed \(percent(marginal)), but your tax is \(money(tax)) in all: \(percent(tax / income)) of what you earn."
    }

    var body: some View {
        Playground(prompt: "Drag the income", readout: readout) {
            GeometryReader { geo in
                let w = geo.size.width
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 2) {
                        ForEach(Array(Self.brackets.enumerated()), id: \.offset) { i, b in
                            let lower = i == 0 ? 0 : Self.brackets[i - 1].upTo
                            let filled = max(0, min(income, b.upTo) - lower) / (b.upTo - lower)
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 8).fill(Palette.cardSunken)
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(Palette.accent.opacity(0.45 + 0.27 * Double(i)))
                                    .frame(width: max(0, (w / 3 - 2) * CGFloat(filled)))
                                Text(percent(b.rate))
                                    .font(.numeric(14, weight: .bold))
                                    .foregroundStyle(Palette.textPrimary)
                                    .frame(maxWidth: .infinity)
                            }
                        }
                    }
                    .frame(height: 46)
                    .animation(Motion.snappy, value: income)
                    HStack {
                        Text("$0"); Spacer(); Text("$40k"); Spacer(); Text("$80k"); Spacer(); Text("$120k")
                    }
                    .font(.appCaption)
                    .foregroundStyle(Palette.textSecondary)
                    Text("Example rates, not real ones.")
                        .font(.appCaption)
                        .foregroundStyle(Palette.textSecondary)
                }
            }
        } controls: {
            PlaygroundSlider(title: "Income", value: $income, range: 0...120000, step: 5000) { money($0) }
        }
    }
}

// MARK: - Present value

/// Drag how far away $1,000 is; what it is worth today shrinks.
private struct PresentValuePlayground: View {
    @State private var years: Double = 10
    @State private var rate = 5

    private var value: Double { 1000 / pow(1 + Double(rate) / 100, years) }

    private var readout: String {
        guard years > 0 else { return "$1,000 now is worth $1,000. Drag it into the future." }
        let t = Int(years)
        return "$1,000 you will get in \(t) year\(t == 1 ? "" : "s") is worth \(money(value)) today, because money now could grow at \(rate)% a year."
    }

    var body: some View {
        Playground(prompt: "Drag how far away the money is", readout: readout) {
            GeometryReader { geo in
                let h = geo.size.height - 22
                HStack(alignment: .bottom, spacing: 28) {
                    column("Today", value, Palette.accent, h)
                    column("In \(Int(years)) years", 1000, Palette.textSecondary.opacity(0.4), h)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .animation(Motion.snappy, value: years)
                .animation(Motion.snappy, value: rate)
            }
        } controls: {
            AppSegmentedPicker("Rate", selection: $rate, options: [3, 5, 8]) { "\($0)% a year" }
            PlaygroundSlider(title: "Years away", value: $years, range: 0...30, step: 1) { "\(Int($0))" }
        }
    }

    private func column(_ title: String, _ amount: Double, _ color: Color, _ height: CGFloat) -> some View {
        VStack(spacing: 6) {
            Text(money(amount)).font(.numeric(15, weight: .bold)).foregroundStyle(Palette.textPrimary).monospacedDigit()
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(color)
                .frame(width: 70, height: max(2, (height - 22) * CGFloat(amount / 1000)))
            Text(title).font(.appSans(11, weight: .semibold)).foregroundStyle(Palette.textSecondary).frame(height: 16)
        }
    }
}
