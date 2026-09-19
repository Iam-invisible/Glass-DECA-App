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
        modifier(HitTarget(minimum: minimum))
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

// MARK: - Accessibility text sizes

//  Everything below is gated on `isAccessibilitySize`, and that gate is the
//  reason an accessibility pass is allowed to touch this design at all.
//
//  §5 and §6 prove the shipped geometry to **134% Dynamic Type** — the header
//  states holding one line on an iPhone 8's 339pt, the arc's ink clearing the
//  stroke by 0.9pt. 134% is `.xxxLarge`, the top of the *non-accessibility*
//  range. So the layout is measured up to XXXL and unmeasured above it, and
//  §3 rules out the Simulator, which means it cannot be re-measured here.
//
//  The gate resolves that: below AX1 every one of these is a no-op and the
//  rendered output is byte-identical to what shipped. At AX1 and above — where
//  nothing was ever measured and text runs to 310% — a relaxed variant takes
//  over. Nothing in the measured range moves.

extension View {

    /// A fixed height below the accessibility sizes, a floor above them.
    ///
    /// The app has ~23 containers that pin a height around text. At default
    /// type they are exactly right and the number was chosen deliberately; at
    /// AX5 the text inside is three times taller than the box holding it, so
    /// the box has to stop being a ceiling.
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

    /// Lifts a line clamp at accessibility sizes.
    ///
    /// `lineLimit(1)` on a title is a layout promise, not an editorial one.
    /// At AX sizes the promise is the thing doing the damage — a clamped line
    /// truncates the words rather than the design.
    @ViewBuilder
    func axLineLimit(_ normal: Int?, accessibility: Int? = nil) -> some View {
        AXGate { isAX in
            self.lineLimit(isAX ? accessibility : normal)
        }
    }

    /// Raises a shrink floor at accessibility sizes.
    ///
    /// `minimumScaleFactor(0.55)` means a student who asked for 200% text gets
    /// roughly default size back, which is the setting working in reverse. The
    /// floor rises toward 1 at AX so the text is allowed to be big and the
    /// container is what gives.
    @ViewBuilder
    func axScale(_ normal: CGFloat, accessibility: CGFloat = 0.9) -> some View {
        AXGate { isAX in
            self.minimumScaleFactor(isAX ? accessibility : normal)
        }
    }
}

/// The touch box, and the one place the student's "bigger tap targets" switch
/// is spent.
///
/// 44 is the HIG minimum and what everything gets by default. The raised value
/// is `Metrics.rowMinHeight` (56) rather than a number invented here — it is
/// already the size a full row of this app is, so a grown glyph button lands on
/// a measurement the design system had rather than between two of them.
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

/// Reads `dynamicTypeSize` once and hands the answer to a builder.
///
/// A plain `@Environment` read cannot live inside a `View` extension, so this
/// carries it. It exists so the three modifiers above read as modifiers at the
/// call site rather than as a conditional the caller has to write out.
struct AXGate<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @ViewBuilder var content: (Bool) -> Content

    var body: some View {
        content(typeSize.isAccessibilitySize)
    }
}

/// An `HStack` below the accessibility sizes and a `VStack` above them.
///
/// Seven rows in the app put a label beside a fixed-width control — a toggle
/// against a 50×30 track, a stepper against a capsule of two buttons. At AX5
/// the label wraps into a tall narrow column beside the control and the row
/// becomes unreadable while the control stays exactly where it was.
///
/// **`AnyLayout`, not `if`/`else`.** A conditional swaps one view for another
/// and SwiftUI treats them as different views; `AnyLayout` changes the
/// arrangement while preserving identity. That matters here because
/// `AppSegmentedPicker` moves its selection capsule with
/// `matchedGeometryEffect`, and a torn identity would tear the capsule with it.
struct AdaptiveStack<Content: View>: View {
    var horizontalSpacing: CGFloat
    var verticalSpacing: CGFloat
    var verticalAlignment: HorizontalAlignment
    @ViewBuilder var content: () -> Content

    @Environment(\.dynamicTypeSize) private var typeSize

    init(horizontalSpacing: CGFloat = 12,
         verticalSpacing: CGFloat = 8,
         verticalAlignment: HorizontalAlignment = .leading,
         @ViewBuilder content: @escaping () -> Content) {
        self.horizontalSpacing = horizontalSpacing
        self.verticalSpacing = verticalSpacing
        self.verticalAlignment = verticalAlignment
        self.content = content
    }

    /// Exposed so a caller can gate its own greedy `.frame(maxWidth: .infinity)`
    /// on the same answer — §8.15: a greedy child that was balanced in a row
    /// takes the whole column once the row becomes one.
    var isStacked: Bool { typeSize.isAccessibilitySize }

    var body: some View {
        let layout = isStacked
            ? AnyLayout(VStackLayout(alignment: verticalAlignment, spacing: verticalSpacing))
            : AnyLayout(HStackLayout(spacing: horizontalSpacing))

        layout { content() }
    }
}
