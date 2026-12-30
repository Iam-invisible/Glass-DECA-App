//
//  FlameMark.swift
//  LCVI DECA Study App
//
//  The streak's flame, drawn for the app. Apple's symbol has its tip hard to
//  one side over a round body, which looks lopsided at the size of a chip.
//  The widget has its own copy in WidgetShared.swift; change both.
//

import SwiftUI

/// Tip in the middle, with a lick of flame on each side.
struct FlameOutline: Shape {
    func path(in r: CGRect) -> Path {
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: r.minX + x * r.width, y: r.minY + y * r.height)
        }
        var p = Path()
        p.move(to: at(0.5, 0))
        p.addCurve(to: at(0.80, 0.47), control1: at(0.49, 0.17), control2: at(0.77, 0.27))
        p.addCurve(to: at(0.87, 0.345), control1: at(0.84, 0.44), control2: at(0.865, 0.40))
        p.addCurve(to: at(1, 0.665), control1: at(0.96, 0.44), control2: at(1, 0.55))
        p.addCurve(to: at(0.5, 1), control1: at(1, 0.86), control2: at(0.78, 1))
        p.addCurve(to: at(0, 0.655), control1: at(0.22, 1), control2: at(0, 0.86))
        p.addCurve(to: at(0.155, 0.275), control1: at(0, 0.51), control2: at(0.06, 0.39))
        p.addCurve(to: at(0.235, 0.435), control1: at(0.16, 0.35), control2: at(0.18, 0.40))
        p.addCurve(to: at(0.5, 0), control1: at(0.25, 0.26), control2: at(0.47, 0.19))
        p.closeSubpath()
        // The gap at its heart, left open by the even-odd fill.
        p.move(to: at(0.5, 0.56))
        p.addCurve(to: at(0.69, 0.815), control1: at(0.51, 0.67), control2: at(0.69, 0.71))
        p.addCurve(to: at(0.5, 0.93), control1: at(0.69, 0.905), control2: at(0.61, 0.93))
        p.addCurve(to: at(0.31, 0.815), control1: at(0.39, 0.93), control2: at(0.31, 0.905))
        p.addCurve(to: at(0.5, 0.56), control1: at(0.31, 0.71), control2: at(0.49, 0.67))
        p.closeSubpath()
        return p
    }
}

/// Takes the foreground colour, as a symbol does.
struct FlameMark: View {
    /// The point size an SF Symbol beside it would take.
    var size: CGFloat = 12

    var body: some View {
        FlameOutline()
            .fill(style: FillStyle(eoFill: true))
            .frame(width: size * 0.92, height: size * 1.21)
    }
}

/// An SF Symbol by name, with the app's own flame where the name is a flame.
struct AppSymbol: View {
    let name: String
    let size: CGFloat
    var weight: Font.Weight = .semibold

    var body: some View {
        if name.hasPrefix("flame") {
            FlameMark(size: size)
        } else {
            Image(systemName: name).font(.system(size: size, weight: weight))
        }
    }
}
