//
//  FloatingGlass.swift
//  LCVI DECA Study App
//
//  The glass under a control that floats over content: the concept feed's
//  action rail and top bar, which cards slide underneath as a reel's do.
//
//  On iOS 26 and later it is the system's Liquid Glass, which refracts what
//  passes under it and answers Reduce Transparency itself. Below that, where
//  `glassEffect` does not exist, it is a frosted material with a hairline rim,
//  and a solid raised fill under Reduce Transparency. The branch is decided by
//  the OS version, so it never switches while the view is alive.
//
//  Only for the layer above content. The HIG keeps Liquid Glass out of the
//  content itself, which is why the day arc draws its own glass instead.
//

import SwiftUI

extension View {
    func floatingGlass<S: InsettableShape>(in shape: S, interactive: Bool = true) -> some View {
        modifier(FloatingGlass(shape: shape, interactive: interactive))
    }
}

private struct FloatingGlass<S: InsettableShape>: ViewModifier {
    let shape: S
    let interactive: Bool
    @Environment(\.glassReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(interactive ? .regular.interactive() : .regular, in: shape)
        } else {
            content
                .background(
                    reduceTransparency
                        ? AnyShapeStyle(Palette.cardRaised)
                        : AnyShapeStyle(.ultraThinMaterial),
                    in: shape)
                .overlay(shape.strokeBorder(Palette.stroke.opacity(0.6), lineWidth: 0.5))
        }
    }
}
