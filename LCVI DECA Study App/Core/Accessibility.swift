//
//  Accessibility.swift
//  LCVI DECA Study App
//
//  Two modifiers that exist because §2.6 draws its own controls.
//
//  A system control arrives with a hit region, a trait and a sensible
//  VoiceOver reading already attached. A hand-drawn one does not, and the
//  cost shows up as glyph buttons that are the size of their glyph and as
//  decorative symbols that get read aloud. These are the two fixes, applied
//  once each rather than twenty-four times by hand.
//

import SwiftUI

extension View {

    /// Grows the *tappable* area to at least `minimum` without touching the ink.
    ///
    /// HIG asks for 44×44pt on iOS. Most of this app's icon buttons draw a
    /// 30–38pt glyph, which is the right size to look at and the wrong size to
    /// hit — a bookmark toggle at 30pt is 46% of the area it needs.
    ///
    /// `.contentShape` is the load-bearing half. A `.frame` alone enlarges the
    /// layout box but leaves the hit region on the rendered content, so the
    /// corners of the new box stay dead; `.contentShape(Rectangle())` claims
    /// the whole box. Applied to the *label* inside a `Button`, not outside it,
    /// so the button's own gesture picks up the enlarged shape.
    ///
    /// The frame is a minimum rather than a fixed size so a control that is
    /// already larger — or that grows under Dynamic Type — is left alone.
    func hitTarget(_ minimum: CGFloat = 44) -> some View {
        frame(minWidth: minimum, minHeight: minimum)
            .contentShape(Rectangle())
    }

    /// Hides an image from VoiceOver because it repeats what the label says.
    ///
    /// The failure this prevents is specific to `.accessibilityElement(children:
    /// .combine)`, which concatenates every child's reading into one string. An
    /// unhidden `Image(systemName: "chevron.right")` inside a combined row makes
    /// VoiceOver say the row's title, then its subtitle, then "chevron right" —
    /// a direction the student cannot act on and did not ask about.
    ///
    /// Use this for anything that is pure decoration or pure repetition. Do not
    /// use it on an image that carries information the label does not: a
    /// correct/wrong marker beside an answer is meaning, not decoration.
    func decorative() -> some View {
        accessibilityHidden(true)
    }
}
