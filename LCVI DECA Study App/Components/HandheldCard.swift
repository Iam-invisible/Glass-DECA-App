//
//  HandheldCard.swift
//  LCVI DECA Study App
//
//  A two-sided card the student holds: it leans toward the finger under a
//  light that stays put, spins over on a sideways swipe, and hands a swipe
//  down to its owner. The profile ticket and every pass in the wallet are one.
//
//  Unlike `TiltCard`, the light is not something the finger carries. It is a
//  fixed lamp at the top-right (§5a's light for every material), and tilting
//  or spinning the card moves the card under it, so the reflection slides
//  across the surface the way it does on a laminated card in the hand.
//

import SwiftUI
import UIKit

struct HandheldCard<Front: View, Back: View>: View {
    /// The card's outline. Fill, shadow, clip and the light all follow it.
    let shape: AnyShape
    /// Off where the card sits in a scroll view, which a zero-distance drag
    /// would make unscrollable. The VoiceOver actions still work, and the
    /// owner shows buttons for the rest (`turnRequest`).
    var interactive: Bool = true
    var onSwipeDown: () -> Void
    /// What a swipe down does, as VoiceOver names it.
    var swipeDownLabel: String
    /// The gloss's strongest white in each scheme. A card with light text on a
    /// filled face passes `GlossLight.peaks(keeping:readableOn:)` so the gloss
    /// cannot wash that text out.
    var gloss: GlossLight.Peaks = .standard
    /// The card's own ground, under each face and under its shadow. A face
    /// that paints its own colour passes it here, so a face drawn at the
    /// other face's taller height never shows a strip of the default card.
    var surface: Color = Palette.card
    /// A line of light round the top, for a card whose face is the blue it is
    /// held up against.
    var hasLitEdge: Bool = false
    /// Turns the card over each time it changes. For a visible Turn over
    /// button where the gestures stand down.
    var turnRequest: Int = 0
    @ViewBuilder var front: () -> Front
    @ViewBuilder var back: () -> Back

    @Environment(\.glassReduceMotion) private var reduceMotion

    /// Touch position from the centre, -1...1 on each axis.
    @State private var lean: CGSize = .zero
    /// Degrees about the vertical axis. A multiple of 180 at rest; odd
    /// multiples show the back.
    @State private var spin: Double = 0
    /// Where the current spin will land. Distance to it stands in for speed.
    @State private var spinTarget: Double = 0
    @State private var spinBase: Double = 0
    @State private var pull: CGFloat = 0
    @State private var phase: Phase = .idle
    @State private var size: CGSize = .zero
    /// Both faces are drawn at the taller one's height, so the card does not
    /// change size as it turns over.
    @State private var faceHeight: CGFloat = 0
    @State private var spinRun = 0

    private enum Phase { case idle, tilt, spin, pull }

    /// Degrees at the very edge of the card.
    private let maxAngle: Double = 9
    /// Degrees of turn per point of swipe.
    private let spinPerPoint: Double = 0.55

    var body: some View {
        ZStack(alignment: .top) {
            face(front(), isBack: false)
            face(back(), isBack: true)
        }
        .onPreferenceChange(FaceHeightKey.self) { faceHeight = $0 }
        .background {
            GeometryReader { geo in
                Color.clear
                    .onAppear { size = geo.size }
                    .onChange(of: geo.size) { size = $0 }
            }
        }
        // Pitch then yaw, as in `TiltCard`, so the lean does not wobble.
        .rotation3DEffect(.degrees(Double(lean.height) * maxAngle),
                          axis: (x: 1, y: 0, z: 0), perspective: 0.6)
        .rotation3DEffect(.degrees(-Double(lean.width) * maxAngle),
                          axis: (x: 0, y: 1, z: 0), perspective: 0.6)
        .animation(reduceMotion ? nil : .interactiveSpring(response: 0.28, dampingFraction: 0.7),
                   value: lean)
        // A card being pulled down tips away and shrinks a little, as if it
        // were already going into the pocket.
        .offset(y: pull)
        .scaleEffect(1 - min(pull, 240) / 2400)
        .contentShape(shape)
        .gesture(drag, including: interactive ? .all : .subviews)
        .onChange(of: turnRequest) { _ in turn(by: 180) }
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Turn over") { turn(by: 180) }
        .accessibilityAction(named: swipeDownLabel) { onSwipeDown() }
    }

    // MARK: Faces

    private func face<V: View>(_ content: V, isBack: Bool) -> some View {
        content
            .background {
                GeometryReader { geo in
                    Color.clear.preference(key: FaceHeightKey.self, value: geo.size.height)
                }
            }
            .frame(maxWidth: .infinity, minHeight: faceHeight, alignment: .top)
            .background(surface)
            .overlay {
                GlossLight(leanX: lean.width, leanY: lean.height, spin: spin,
                           peaks: gloss)
                    .allowsHitTesting(false)
            }
            .overlay {
                if hasLitEdge {
                    // Half of the line is clipped off, which leaves a point.
                    shape.stroke(LinearGradient(stops: [.init(color: .white.opacity(0.42), location: 0),
                                                        .init(color: .white.opacity(0.1), location: 0.4),
                                                        .init(color: .clear, location: 0.6)],
                                                startPoint: .top, endPoint: .bottom),
                                 lineWidth: 2)
                        .allowsHitTesting(false)
                }
            }
            .clipShape(shape)
            // The shadow is the opaque shape's, as in `CardBackground`, so the
            // card's contents are never rendered offscreen for it.
            .background(
                shape
                    .fill(surface)
                    // Inside the face's edge, so its colour never shows round it.
                    .padding(1)
                    .shadow(color: Palette.shadow.opacity(0.10), radius: 18, x: 0, y: 8)
            )
            .modifier(SpinFace(angle: spin, target: spinTarget, isBack: isBack))
    }

    // MARK: Gesture

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let dx = value.translation.width
                let dy = value.translation.height

                // Decide once what the finger is doing, after it has moved far
                // enough to mean something. Until then it is a lean.
                if phase == .idle || phase == .tilt, hypot(dx, dy) > 14 {
                    if abs(dx) > abs(dy) {
                        phase = .spin
                        spinBase = spinTarget
                        lean = .zero
                    } else if dy > 0 {
                        phase = .pull
                        lean = .zero
                    } else {
                        phase = .tilt
                    }
                } else if phase == .idle {
                    phase = .tilt
                }

                switch phase {
                case .tilt:
                    applyLean(value.location)
                case .spin:
                    // Follows the finger exactly, so no animation.
                    withTransaction(Transaction(animation: nil)) {
                        spin = spinBase + dx * spinPerPoint
                        spinTarget = spin
                    }
                case .pull:
                    withTransaction(Transaction(animation: nil)) {
                        // Resists a little, so it feels like pushing into
                        // something rather than sliding on glass.
                        pull = max(0, dy) * 0.85
                    }
                case .idle:
                    break
                }
            }
            .onEnded { value in
                switch phase {
                case .spin: finishSpin(value)
                case .pull: finishPull(value)
                default: break
                }
                phase = .idle
                lean = .zero
            }
    }

    private func applyLean(_ location: CGPoint) {
        guard !reduceMotion, size.width > 0, size.height > 0 else { return }
        lean = CGSize(width: clamp((location.x - size.width / 2) / (size.width / 2)),
                      height: clamp((location.y - size.height / 2) / (size.height / 2)))
    }

    /// Lands on the nearest face to where the throw would have carried it,
    /// always at least one half-turn for a real swipe, and never more than
    /// three full turns however hard it is flicked.
    private func finishSpin(_ value: DragGesture.Value) {
        let thrown = spinBase + value.predictedEndTranslation.width * spinPerPoint
        var target = (thrown / 180).rounded() * 180
        if target == spinBase, abs(value.translation.width) > 30 {
            target = spinBase + (value.translation.width > 0 ? 180 : -180)
        }
        let limit = 180.0 * 6
        target = min(max(target, spinBase - limit), spinBase + limit)
        land(on: target)
    }

    private func turn(by degrees: Double) {
        land(on: spinTarget + degrees)
    }

    private func land(on target: Double) {
        spinTarget = target
        spinRun += 1
        let run = spinRun
        let distance = abs(target - spin)
        guard !reduceMotion else {
            spin = target
            return
        }
        // The celebration badge's decay curve: quick off the finger, a long
        // slow settle onto the face.
        let duration = 0.45 + distance / 1400
        withAnimation(.timingCurve(0.2, 0.55, 0.3, 1.0, duration: duration)) {
            spin = target
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + duration * 0.8) {
            guard run == spinRun, distance > 0 else { return }
            Haptics.impact(.light, intensity: 0.6)
        }
    }

    private func finishPull(_ value: DragGesture.Value) {
        if value.translation.height > 110 || value.predictedEndTranslation.height > 280 {
            Haptics.impact(.medium, intensity: 0.8)
            onSwipeDown()
            withTransaction(Transaction(animation: nil)) { pull = 0 }
        } else {
            withAnimation(reduceMotion ? nil : Motion.snappy) { pull = 0 }
        }
    }

    private func clamp(_ value: CGFloat) -> CGFloat { min(1, max(-1, value)) }
}

// MARK: - Pieces

private struct FaceHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// One face of a card turning about its vertical axis. The back is turned a
/// half-turn further than the front, so it reads the right way round when it
/// comes into view, and each face hides exactly as it goes edge-on.
/// `Animatable`, so that happens on the frame rather than at the end (§8.10).
private struct SpinFace: ViewModifier, Animatable {
    var angle: Double
    let target: Double
    let isBack: Bool

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    func body(content: Content) -> some View {
        let turned = angle + (isBack ? 180 : 0)
        let normal = (turned.truncatingRemainder(dividingBy: 360) + 360)
            .truncatingRemainder(dividingBy: 360)
        let visible = normal <= 90 || normal >= 270
        // Distance still to travel stands in for speed, as in `TopSpin`: a
        // fast turn blurs and a settling one sharpens.
        let speed = min(1, abs(target - angle) / 540)
        return content
            .opacity(visible ? 1 : 0)
            .rotation3DEffect(.degrees(turned), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
            .blur(radius: speed * 3)
            .accessibilityHidden(!visible)
    }
}

/// The light on the card, from a lamp that does not move.
///
/// Two layers. A **shade** falls away from the lit top-right corner, which is
/// what gives a light card any depth on a light page, where a white highlight
/// has no headroom to show (§8.41). And a **gloss**, a soft diagonal band of
/// reflection that sits near the lit corner at rest and slides as the card
/// tilts; a spin carries it right across once per half-turn, which is the
/// flash a card gives as it turns under a light. It falls off smoothly on both
/// sides of its centre line, so it is never a stripe with edges (§8.50).
struct GlossLight: View, Animatable {
    var leanX: CGFloat
    var leanY: CGFloat
    var spin: Double
    /// The white band's peak in each scheme.
    var peaks: Peaks = .standard

    struct Peaks: Equatable {
        var light: Double
        var dark: Double

        /// Tuned on the default theme: at rest the band sits over the ticket's
        /// "No.", and page ink on the deep accent falls from 7.81 to 4.82 at
        /// 0.18 of white, where 0.30 took it to 3.52.
        static let standard = Peaks(light: 0.18, dark: 0.14)
    }

    var animatableData: AnimatablePair<Double, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(spin, AnimatablePair(leanX, leanY)) }
        set {
            spin = newValue.first
            leanX = newValue.second.first
            leanY = newValue.second.second
        }
    }

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let sweep = sin(spin * .pi / 180)
        // Along the diagonal from the lit corner (0) to the far one (1).
        let centre = Double(0.24 - leanX * 0.22 + leanY * 0.16) + sweep * 0.85
        ZStack {
            LinearGradient(colors: [.clear, Palette.shadow.opacity(scheme == .dark ? 0.22 : 0.07)],
                           startPoint: .topTrailing, endPoint: .bottomLeading)
            // Capped by the text on a card's filled face (see
            // `peaks(keeping:readableOn:)`). The shade carries the light on a
            // pale body instead.
            LinearGradient(stops: Self.band(centre: centre, peak: scheme == .dark ? peaks.dark : peaks.light),
                           startPoint: .topTrailing, endPoint: .bottomLeading)
        }
    }

    /// The strongest gloss in each scheme that keeps `ink` at 4.5:1 on `band`,
    /// never above the standard peaks.
    ///
    /// The default was tuned on the Classic theme and is wrong for three
    /// others. White lifts a band toward the pale text on it, and a lighter
    /// band has less room to give: at 0.18 the ticket's header measured 4.44
    /// on Red, 3.53 on Orange and 3.45 on Yellow. Solving for each theme gives
    /// 0.173, 0.064 and 0.059, and leaves the other seven at 0.18, so nothing
    /// changes where nothing was wrong. Resolved from the colours in use, so a
    /// later theme is covered without being listed here.
    ///
    /// Dark mode is solved the same way. The ticket never needs it (its band
    /// carries dark text there, which white only lifts), but the wallet's
    /// badge cards keep their colours in both schemes: the Classic blue face
    /// holds pale text at 5.58 and only takes 0.10 of white before it drops
    /// under 4.5, against the 0.14 dark mode would otherwise give it. The
    /// wallet passes its fainter secondary ink, so its cap is lower still
    /// (`CardFinish.gloss`).
    static func peaks(keeping ink: Color, readableOn band: Color) -> Peaks {
        Peaks(light: peak(keeping: ink, readableOn: band, style: .light, limit: Peaks.standard.light),
              dark: peak(keeping: ink, readableOn: band, style: .dark, limit: Peaks.standard.dark))
    }

    private static func peak(keeping ink: Color, readableOn band: Color,
                             style: UIUserInterfaceStyle, limit: Double) -> Double {
        let traits = UITraitCollection(userInterfaceStyle: style)
        let text = luminance(UIColor(ink).resolvedColor(with: traits))
        let ground = UIColor(band).resolvedColor(with: traits)
        func ratio(_ white: Double) -> Double {
            let lifted = luminance(ground, whiteMix: white)
            return (max(text, lifted) + 0.05) / (min(text, lifted) + 0.05)
        }
        let floor = 4.5
        if ratio(limit) >= floor { return limit }
        if ratio(0) < floor { return 0 }
        var low = 0.0
        var high = limit
        for _ in 0..<24 {
            let mid = (low + high) / 2
            if ratio(mid) >= floor { low = mid } else { high = mid }
        }
        return low
    }

    /// Relative luminance after mixing `whiteMix` of white over the colour,
    /// the way the gloss composites.
    private static func luminance(_ color: UIColor, whiteMix: Double = 0) -> Double {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        func channel(_ c: CGFloat) -> Double {
            let v = Double(c) * (1 - whiteMix) + whiteMix
            return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b)
    }

    /// A smooth hump of white centred on `centre`, sampled into stops so it
    /// stays valid wherever the centre is, including off the card.
    private static func band(centre: Double, peak: Double) -> [Gradient.Stop] {
        let width = 0.26
        return (0...16).map { index in
            let location = Double(index) / 16
            let distance = min(1, abs(location - centre) / width)
            let falloff = (1 - distance) * (1 - distance)
            return Gradient.Stop(color: .white.opacity(peak * falloff), location: location)
        }
    }
}
