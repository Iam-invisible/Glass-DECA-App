//
//  Accessibility.swift
//  LCVI DECA Study App
//
//  Shared hit-target and VoiceOver helpers for custom controls.
//

import SwiftUI

extension View {

    /// Expands the tappable area to at least `minimum` without enlarging its ink.
    func hitTarget(_ minimum: CGFloat = 44) -> some View {
        modifier(HitTarget(minimum: minimum))
    }

    /// Hides decorative or repeated images from VoiceOver. Do not use for
    /// images that carry information missing from the text label.
    func decorative() -> some View {
        accessibilityHidden(true)
    }
}

// MARK: - Accessibility text sizes

//  These modifiers change layout only at accessibility Dynamic Type sizes.

extension View {

    /// Uses a fixed height normally and a minimum height at accessibility sizes.
    @ViewBuilder
    func relaxedFrame(height: CGFloat, alignment: Alignment = .center) -> some View {
        AXGate { isAX in
            if isAX {
                self.frame(minHeight: height, alignment: alignment)
            } else {
                self.frame(height: height, alignment: alignment)
            }
        }
    }

    /// Replaces the normal line limit at accessibility sizes.
    @ViewBuilder
    func axLineLimit(_ normal: Int?, accessibility: Int? = nil) -> some View {
        AXGate { isAX in
            self.lineLimit(isAX ? accessibility : normal)
        }
    }

    /// Uses a higher scale floor at accessibility sizes so text remains large.
    @ViewBuilder
    func axScale(_ normal: CGFloat, accessibility: CGFloat = 0.9) -> some View {
        AXGate { isAX in
            self.minimumScaleFactor(isAX ? accessibility : normal)
        }
    }
}

/// Grows only the touch area of a control whose drawn height is
/// `visibleHeight`, and leaves layout alone: the padding that enlarges the hit
/// shape is taken straight back, so a 34pt pill that sets its row's height
/// keeps the row 34pt tall. Use where `hitTarget()`'s frame would move a
/// measured layout at default sizes.
extension View {
    func hitOutset(visibleHeight: CGFloat) -> some View {
        modifier(HitOutset(visibleHeight: visibleHeight))
    }
}

private struct HitOutset: ViewModifier {
    let visibleHeight: CGFloat

    @Environment(\.glassLargerTapTargets) private var prefersLarger

    func body(content: Content) -> some View {
        let side: CGFloat = prefersLarger ? Metrics.rowMinHeight : 44
        let outset = max(0, (side - visibleHeight) / 2)
        content
            .padding(outset)
            .contentShape(Rectangle())
            .padding(-outset)
    }
}

/// Applies the standard 44pt target or the optional 56pt target.
private struct HitTarget: ViewModifier {
    let minimum: CGFloat

    @Environment(\.glassLargerTapTargets) private var prefersLarger

    func body(content: Content) -> some View {
        let side = prefersLarger ? max(minimum, Metrics.rowMinHeight) : minimum
        content
            .frame(minWidth: side, minHeight: side)
            .contentShape(Rectangle())
    }
}

/// Makes the accessibility text-size state available to modifier builders.
struct AXGate<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @ViewBuilder var content: (Bool) -> Content

    var body: some View {
        content(typeSize.isAccessibilitySize)
    }
}

/// Switches from a row to a column at accessibility text sizes while preserving
/// child identity through `AnyLayout`.
struct AdaptiveStack<Content: View>: View {
    var horizontalSpacing: CGFloat
    var verticalSpacing: CGFloat
    var verticalAlignment: HorizontalAlignment
    /// How the row lines up while it is a row.
    var rowAlignment: VerticalAlignment
    @ViewBuilder var content: () -> Content

    @Environment(\.dynamicTypeSize) private var typeSize

    init(horizontalSpacing: CGFloat = 12,
         verticalSpacing: CGFloat = 8,
         verticalAlignment: HorizontalAlignment = .leading,
         rowAlignment: VerticalAlignment = .center,
         @ViewBuilder content: @escaping () -> Content) {
        self.horizontalSpacing = horizontalSpacing
        self.verticalSpacing = verticalSpacing
        self.verticalAlignment = verticalAlignment
        self.rowAlignment = rowAlignment
        self.content = content
    }

    /// Lets a caller disable full-width children when the row becomes a column.
    var isStacked: Bool { typeSize.isAccessibilitySize }

    var body: some View {
        let layout = isStacked
            ? AnyLayout(VStackLayout(alignment: verticalAlignment, spacing: verticalSpacing))
            : AnyLayout(HStackLayout(alignment: rowAlignment, spacing: horizontalSpacing))

        layout { content() }
    }
}
