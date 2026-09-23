//
//  TiltCard.swift
//  LCVI DECA Study App
//
//  Touch-responsive card with separate pitch and yaw plus a moving highlight.
//

import SwiftUI

struct TiltCard<Content: View>: View {
    /// What starts the lean.
    enum Activation {
        /// Leans the moment a finger lands. For a card that owns the screen.
        case touch
        /// Leans only after a short hold. Required inside a `ScrollView`: a
        /// zero-distance drag claims the touch immediately, and a list of cards
        /// that each did that would be a list you could not scroll.
        case press
    }

    /// Degrees at the very edge of the card.
    var maxAngle: Double = 14
    var activation: Activation = .touch
    /// The card's own corner radius, so the highlight is masked to its shape
    /// rather than to a rectangle behind it.
    var cornerRadius: CGFloat = 20
    /// Called when the touch was a tap rather than a drag. Without this the
    /// gesture would swallow taps; a card that cannot be dismissed by
    /// tapping the obvious thing in the middle of the screen.
    var onTap: (() -> Void)? = nil
    /// The card's outline when it is not a plain rounded rectangle, such as a
    /// ticket with notches. The highlight and the touch area follow it.
    var shape: AnyShape? = nil
    /// Clips the content to the card's outline. Off for a card that draws its
    /// own shadow, which a clip would cut away; the highlight is still masked.
    var clipsContent: Bool = true

    @ViewBuilder var content: () -> Content

    @Environment(\.glassReduceMotion) private var reduceMotion

    /// Touch position relative to the centre, each axis running -1 to 1.
    @State private var lean: CGSize = .zero
    @State private var touching = false
    /// Where the highlight sits, in the card's own coordinates.
    @State private var glint: CGPoint = .zero
    /// The card's own size, measured from a background probe.
    @State private var measured: CGSize = .zero

    /// True from the moment a `.press` card is actually picked up until it is
    /// put back down. A hold that ends is not a tap, and this is what tells the
    /// two apart.
    @State private var pickedUp = false
    /// When the last pickup ended. Needed as well as `pickedUp` because the
    /// order in which the tilt gesture and the tap recogniser are told about
    /// the same lift is not defined; see `tapRecogniser`.
    @State private var putDownAt: Date = .distantPast

    /// Below this a touch counts as a tap, not a drag. Loose enough to survive
    /// the few points a finger moves while pressing.
    private static var tapSlop: CGFloat { 10 }

    /// Black on paper, white on black; see the overlay below. Computed rather
    /// than stored: `TiltCard` is generic over its content, and a generic type
    /// cannot hold a static stored property.
    private static var glintInk: Color { Color(lightHex: 0x000000, darkHex: 0xFFFFFF) }

    private var cardShape: AnyShape {
        shape ?? AnyShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    var body: some View {
        content()
            .overlay {
                if touching && !reduceMotion {
                    // Invert the highlight with the colour scheme so it stays visible.
                    RadialGradient(colors: [Self.glintInk.opacity(0.28), .clear],
                                   center: .center,
                                   startRadius: 1,
                                   endRadius: max(measured.width, measured.height) * 0.55)
                        .frame(width: measured.width * 1.4, height: measured.height * 1.4)
                        .position(glint)
                        .clipShape(cardShape)
                        .allowsHitTesting(false)
                }
            }
            // Fixed for the life of an instance, so this branch never swaps
            // the subtree out from under its state (§8.66).
            .modifier(OptionalClip(shape: clipsContent ? cardShape : nil))
            // Pitch first, then yaw. Applied the other way round the yaw would
            // turn the already-pitched card about a tilted axis, which is the
            // wobble this is avoiding.
            .rotation3DEffect(.degrees(lean.height * maxAngle),
                              axis: (x: 1, y: 0, z: 0), perspective: 0.65)
            .rotation3DEffect(.degrees(-lean.width * maxAngle),
                              axis: (x: 0, y: 1, z: 0), perspective: 0.65)
            // A card being handled comes slightly toward you.
            .scaleEffect(touching && !reduceMotion ? 1.04 : 1)
            .animation(reduceMotion ? nil : .interactiveSpring(response: 0.28,
                                                               dampingFraction: 0.7),
                       value: lean)
            .animation(reduceMotion ? nil : Motion.gentle, value: touching)
            // Measured from a background rather than by wrapping everything in
            // a GeometryReader. A GeometryReader as the root would expand to
            // whatever space it is offered, which is right for a fixed-size
            // badge and wrong for a list row that should size to its own text.
            .background {
                GeometryReader { geo in
                    Color.clear
                        .onAppear { measured = geo.size }
                        .onChange(of: geo.size) { measured = $0 }
                }
            }
            .contentShape(cardShape)
            .gesture(tiltGesture())
            .simultaneousGesture(tapRecogniser())
            // Expose an activation path to VoiceOver only when the card can act.
            .accessibilityAddTraits(onTap == nil ? [] : .isButton)
            .accessibilityAction {
                if let onTap { onTap() }
            }
    }

    /// Handles quick taps alongside the long-press sequence used in scroll views.
    private func tapRecogniser() -> some Gesture {
        TapGesture().onEnded {
            guard activation == .press else { return }
            // A hold that ends is a put-down, not a tap. Checked two ways
            // because this and `release()` are told about the same lift in an
            // undefined order: `pickedUp` catches the case where this runs
            // first, `putDownAt` the case where `release()` already did.
            guard !pickedUp, Date().timeIntervalSince(putDownAt) > 0.3 else { return }
            onTap?()
        }
    }

    /// Erased to `AnyGesture` so the two activations can share one return type.
    /// `map` throws the value away for the same reason; a sequenced gesture
    /// and a drag do not otherwise agree on what they produce.
    private func tiltGesture() -> AnyGesture<Void> {
        switch activation {
        case .touch:
            // Zero minimum distance so the lean starts on contact rather than
            // after the finger has already travelled.
            return AnyGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { apply($0.location) }
                    .onEnded { value in
                        release()
                        let travelled = hypot(value.translation.width, value.translation.height)
                        if travelled < Self.tapSlop { onTap?() }
                    }
                    .map { _ in () }
            )

        case .press:
            return AnyGesture(
                LongPressGesture(minimumDuration: 0.16)
                    .sequenced(before: DragGesture(minimumDistance: 0))
                    .onChanged { value in
                        // `.second(true, _)` is the long press having succeeded,
                        // which is exactly the moment the card becomes the
                        // student's to turn; whether or not they move it after.
                        guard case .second(true, let drag) = value else { return }
                        pickedUp = true
                        if let drag {
                            apply(drag.location)
                        } else if !touching {
                            // Picked up but not yet moved. The lift and the
                            // tap both land here, which is what tells a student
                            // the card is now theirs to turn.
                            touching = true
                            Haptics.tap()
                        }
                    }
                    .onEnded { _ in release() }
                    .map { _ in () }
            )
        }
    }

    private func apply(_ location: CGPoint) {
        guard !reduceMotion, measured.width > 0, measured.height > 0 else { return }
        touching = true
        glint = location
        lean = CGSize(width: clamp((location.x - measured.width / 2) / (measured.width / 2)),
                      height: clamp((location.y - measured.height / 2) / (measured.height / 2)))
    }

    private func release() {
        // Only a real pickup stamps the clock. A press that never reached
        // 0.16 s must leave `putDownAt` alone, or it would suppress the very
        // tap it just was.
        if pickedUp {
            putDownAt = Date()
            pickedUp = false
        }
        touching = false
        lean = .zero
    }

    /// The touch can land outside the frame once a finger slides off the edge,
    /// and an unclamped value would keep tilting past the intended limit.
    private func clamp(_ value: CGFloat) -> CGFloat {
        min(1, max(-1, value))
    }
}

private struct OptionalClip: ViewModifier {
    let shape: AnyShape?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let shape { content.clipShape(shape) } else { content }
    }
}
