//
//  MetalAmbientCanvas.swift
//  LCVI DECA Study App
//
//  The ambient light field and the interactive dot field, on the GPU.
//
//  Why Metal at all: SwiftUI's shader entry points — colorEffect, layerEffect,
//  ShaderLibrary — are iOS 17, and the iPhone 8 tops out at 16.7. Metal itself
//  shipped in iOS 8 and the A11 is a Metal 2 part, so the GPU was never out of
//  reach. iOS 17 added the convenience, not the capability.
//
//  Two surfaces come out of one shader:
//
//  - `MetalAmbientCanvas` — opaque, behind every screen via appCanvas().
//  - `MetalDotsOverlay` — transparent, dots only, for the onboarding and
//    consent screens which already own their backdrop.
//
//  Where the dots are NOT drawn, and why. Anything where the student is
//  actually working a question — practice sessions, mock exams and their
//  review, the mistake notebook, Quick Think, a roleplay — passes
//  `appCanvas(dots: false)`. A field that answers your finger is an invitation
//  to touch it, and the one screen that must not invite a stray touch is the
//  one with four answer choices on it. Browsing screens keep the dots: picking
//  a topic is not the same act as answering.
//
//  Five decisions worth not rediscovering:
//
//  1. It subclasses MTKView and overrides `draw(_:)` rather than conforming to
//     MTKViewDelegate. The target sets SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor
//     (§8.21), so a delegate's nonisolated `draw(in:)` cannot reach this type's
//     own stored properties without `nonisolated` scattered through it. UIView's
//     `draw(_:)` is already main-actor. Apple documents both; only one is
//     warning-free under this build setting.
//
//  2. Touches are observed, never taken. A UIGestureRecognizer that never
//     leaves .possible, with cancelsTouchesInView false, sees every touch in
//     the window and competes with nothing — which matters because §8.39 is
//     this codebase's standing scar from a gesture that did arbitrate. The
//     canvas sits in `.background()` and could not receive touches itself.
//
//  3. Ripples carry age in seconds, computed CPU-side each frame, so nothing
//     has to reconcile clocks to draw one. The field itself does read a shared
//     clock, `MetalAmbient.epoch`, and has to: a tab switch rebuilds the
//     canvas, and a per-view epoch restarted the field from scratch every
//     time. See that property.
//
//  4. The pixel format is .bgra8Unorm, not .bgra8Unorm_srgb, so the component
//     values written are the values shown. Palette colours come out of UIKit
//     already in sRGB; the _srgb format would convert a second time and lift
//     the whole field.
//
//  5. It pauses aggressively, but no longer steps down to 20fps when idle.
//     It used to, because the old drift was a 48-second cycle that nobody
//     could see move. The field now changes by 30 levels a second, which
//     juddered at 20. That is a real added cost on an A11 and the reason to
//     watch the debug readout on one.
//     appCanvas() is applied at 28 call sites and a pushed screen leaves the
//     one beneath it alive, so without pausing an A11 would drive several
//     full-screen shaders at once. Backgrounding is its own reason: drawing
//     there is a GPU-access fault waiting to happen, not merely waste.
//

import SwiftUI
import MetalKit
import QuartzCore

// MARK: - Uniforms

/// Must match `AmbientUniforms` in Shaders/Ambient.metal — same fields, same
/// order, 128 bytes — the shader static_asserts its own size, so a drift
/// there is a build error rather than a silent misread.
struct AmbientUniforms {
    var resolution: SIMD2<Float>
    var time: Float
    var intensity: Float
    var colorA: SIMD4<Float>
    var colorB: SIMD4<Float>
    var colorC: SIMD4<Float>
    var background: SIMD4<Float>
    var dotColor: SIMD4<Float>
    var fieldStrength: Float
    var dotStrength: Float
    var spacing: Float
    var dotRadius: Float
    var rippleCount: Int32
    /// Pixels per point, so the shader can work in physical units.
    var pixelsPerPoint: Float = 1
    /// This view's top-left corner in window pixels.
    var origin: SIMD2<Float> = .zero
    var pad1: Float = 0
    var pad2: Float = 0
}

enum DotField {
    /// Grid pitch in points, measured off the reference recording — its
    /// horizontal and vertical autocorrelation both peak at ~16.5px on a
    /// roughly 1:1 px/pt capture.
    static let spacing: CGFloat = 16
    /// Radius at full brightness. The reference's brightest dot has a 3px
    /// full-width-half-maximum, so 1.5 is the lit size; a dark dot shrinks to
    /// 30% of it.
    static let radius: CGFloat = 1.5
    /// Multiplier on the floored field, before the shader's 1.25 exponent.
    static let fieldGain: Double = 2.50
    /// The ground the dots sit on.
    ///
    /// This is the one place the reference and the palette disagree, so it is
    /// a decision rather than a copy. The reference's ground is exactly zero;
    /// `Palette.canvas` dark is #0D1219, which reads visibly navy beside it and
    /// lifts the floor under every dim dot — the reference's median dot is only
    /// 8 above its ground, so a ground of 18.7 erases the bottom half of the
    /// range the cloud is built from. Dark mode therefore goes to black here.
    ///
    /// Light mode keeps the canvas: the reference is a dark design, and its
    /// light analogue is dark dots on the app's own paper rather than an
    /// inverted black.
    ///
    /// The seam this accepts: `PracticeSessionView` and the mock exam runner
    /// paint `Palette.canvas` directly and stay #0D1219. They are never on
    /// screen beside a dot field, so the step is not visible in use. Set this
    /// to `Palette.canvas` to give that up and match the palette exactly.
    static let ground = Color(lightHex: 0xF4F6FA, darkHex: 0x000000)

    /// Peak ink. Fitted with `fieldGain`, the shader's floor and its exponent
    /// against the reference's per-dot brightness distribution: median 8, 75th
    /// 42, 90th 100, 99th 143, peak 165 above ground. Mean error 5.1 of 255
    /// levels, which is closer than eye-matching gets.
    static let strength: Float = 0.70

    /// Light mode carries less, and this is a judgement the reference cannot
    /// make for us — it is a dark design and has no light half to copy. At the
    /// dark value a lit dot lands near #1E2A3C on paper, which stops being a
    /// texture and starts being a printed halftone competing with the type.
    /// Roughly half gets the same cloud at a weight the page can hold.
    static let lightStrength: Float = 0.40

    static func strength(for traits: UITraitCollection) -> Float {
        traits.userInterfaceStyle == .light ? lightStrength : strength
    }
    /// Seconds before a ripple has fully faded. Must match kRippleLife.
    static let rippleLife: CFTimeInterval = 1.6
    static let maxRipples = 8
}

// MARK: - Pipeline

/// Device, queue and pipeline, built once. A pipeline state is immutable and
/// expensive to compile, so caching it is correct — unlike a scaled font,
/// which is the cache that bites (§8.7).
enum MetalAmbient {
    /// One clock for every canvas in the app.
    ///
    /// Each view used to keep its own, which was invisible while the field
    /// drifted on a 48-second cycle and became a glitch the moment it started
    /// changing 30 levels a second: RootView gives its content `.id(tab)`, so
    /// a tab switch destroys the canvas and builds a new one, and a new one
    /// started at t=0 — a completely different field, since this one
    /// decorrelates in well under a second. Sharing the epoch means the
    /// replacement draws exactly what its predecessor would have.
    ///
    /// Taken once, at first use, rather than from CACurrentMediaTime's own
    /// zero — that is time since boot, and a phone up for a fortnight would
    /// hand the shader a number with no float precision left in it.
    static let epoch = CACurrentMediaTime()

    struct Context {
        let device: MTLDevice
        let queue: MTLCommandQueue
        let pipeline: MTLRenderPipelineState
    }

    static let context: Context? = {
        guard let device = MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary(),
              let vertexFunction = library.makeFunction(name: "ambient_vertex"),
              let fragmentFunction = library.makeFunction(name: "ambient_fragment")
        else { return nil }

        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = vertexFunction
        descriptor.fragmentFunction = fragmentFunction

        // Straight alpha, not premultiplied — the shader hands back the dot's
        // own colour and an alpha, which is what the transparent overlay needs.
        // The opaque path writes alpha 1 and so is unaffected.
        let attachment = descriptor.colorAttachments[0]
        attachment?.pixelFormat = .bgra8Unorm
        attachment?.isBlendingEnabled = true
        attachment?.rgbBlendOperation = .add
        attachment?.alphaBlendOperation = .add
        attachment?.sourceRGBBlendFactor = .sourceAlpha
        attachment?.sourceAlphaBlendFactor = .sourceAlpha
        attachment?.destinationRGBBlendFactor = .oneMinusSourceAlpha
        attachment?.destinationAlphaBlendFactor = .oneMinusSourceAlpha

        guard let pipeline = try? device.makeRenderPipelineState(descriptor: descriptor) else {
            return nil
        }
        return Context(device: device, queue: queue, pipeline: pipeline)
    }()
}

// MARK: - Touches

/// Where the student last touched, in window coordinates, with the time it
/// happened. Polled by `draw(_:)` rather than published, because a store that
/// invalidated SwiftUI on every touch would redraw the whole screen to move
/// some dots.
final class AmbientTouchStore {
    static let shared = AmbientTouchStore()

    struct Ripple {
        let window: CGPoint
        let started: CFTimeInterval
    }

    private var ripples: [Ripple] = []
    private var lastSpawn: CGPoint = .zero

    /// A drag has to travel this far in points before it sheds another ripple.
    /// Without it a scroll would spawn one per frame and the field would boil.
    private let dragPitch: CGFloat = 26

    func record(_ point: CGPoint, isNewTouch: Bool) {
        if !isNewTouch {
            let travelled = hypot(point.x - lastSpawn.x, point.y - lastSpawn.y)
            guard travelled > dragPitch else { return }
        }
        lastSpawn = point
        ripples.append(Ripple(window: point, started: CACurrentMediaTime()))
        if ripples.count > DotField.maxRipples {
            ripples.removeFirst(ripples.count - DotField.maxRipples)
        }
    }

    /// Drops what has faded and returns what is still travelling.
    func live(at now: CFTimeInterval) -> [Ripple] {
        ripples.removeAll { now - $0.started > DotField.rippleLife }
        return ripples
    }
}

/// Sees every touch in the window and claims none of them. It never leaves
/// .possible, so it never competes for a touch the way §8.39's tilt gesture
/// did — there is no arbitration for it to win or lose.
final class AmbientTouchObserver: UIGestureRecognizer {
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        report(touches, isNewTouch: true)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        report(touches, isNewTouch: false)
    }

    private func report(_ touches: Set<UITouch>, isNewTouch: Bool) {
        guard let touch = touches.first, let window = touch.window else { return }
        AmbientTouchStore.shared.record(touch.location(in: window), isNewTouch: isNewTouch)
    }
}

// MARK: - Debug stats

/// What the DEBUG readout shows.
///
/// Deliberately not an ObservableObject. `began()` and `ended()` are called
/// from `didMoveToWindow`, which runs inside SwiftUI's own update pass, and
/// publishing from there is the "Publishing changes from within view updates
/// is not allowed" violation — it forces an extra pass and can disturb an
/// animation already in flight, which is exactly when a tab transition is
/// running. The readout samples these on its own clock instead, so a canvas
/// mounting can never invalidate a view.
final class AmbientMetalStats {
    static let shared = AmbientMetalStats()

    /// Total draws a second across every live view — not per view. Two views
    /// running at 30 reads as 60, which is the point: stacked canvases are the
    /// failure mode worth seeing.
    private(set) var drawsPerSecond: Int = 0
    /// How many views are currently driving a display link.
    private(set) var running: Int = 0

    private var draws = 0
    private var windowStarted = CACurrentMediaTime()

    func recordDraw() {
        draws += 1
        let now = CACurrentMediaTime()
        let elapsed = now - windowStarted
        guard elapsed >= 1 else { return }
        drawsPerSecond = Int((Double(draws) / elapsed).rounded())
        draws = 0
        windowStarted = now
    }

    func began() { running += 1 }

    func ended() { running = max(0, running - 1) }
}

// MARK: - The view

final class AmbientMetalView: MTKView {
    var uniforms = AmbientUniforms(
        resolution: SIMD2<Float>(1, 1),
        time: 0,
        intensity: Float(DotField.fieldGain),
        colorA: SIMD4<Float>(repeating: 0),
        colorB: SIMD4<Float>(repeating: 0),
        colorC: SIMD4<Float>(repeating: 0),
        background: SIMD4<Float>(repeating: 0),
        dotColor: SIMD4<Float>(repeating: 0),
        fieldStrength: 1,
        dotStrength: 0,
        // In points — draw(_:) converts. These are only the values a first
        // frame would use if it somehow beat updateUIView to it.
        spacing: Float(DotField.spacing),
        dotRadius: Float(DotField.radius),
        rippleCount: 0
    )

    /// False under Reduce Motion — the light stays, the drift and the ripples
    /// stop. A paused view draws once, so a static field is what remains.
    var animated = true {
        didSet { if animated != oldValue { syncRunState() } }
    }

    private var onScreen = false
    private var backgrounded = false
    private var counted = false

    init(metal: MetalAmbient.Context?, transparent: Bool) {
        super.init(frame: .zero, device: metal?.device)
        configure(transparent: transparent)
    }

    required init(coder: NSCoder) {
        super.init(coder: coder)
        configure(transparent: false)
    }

    private func configure(transparent: Bool) {
        colorPixelFormat = .bgra8Unorm
        framebufferOnly = true
        // 30 rather than 60. The field is fitted to change 30 levels a
        // second, which 30fps carries; 60 would double an A11's work for
        // motion this slow.
        preferredFramesPerSecond = 30
        isPaused = true
        enableSetNeedsDisplay = false

        if transparent {
            isOpaque = false
            layer.isOpaque = false
            clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        } else {
            isOpaque = true
        }

        let center = NotificationCenter.default
        center.addObserver(self,
                           selector: #selector(handleBackground),
                           name: UIApplication.didEnterBackgroundNotification,
                           object: nil)
        center.addObserver(self,
                           selector: #selector(handleForeground),
                           name: UIApplication.willEnterForegroundNotification,
                           object: nil)
    }

    @objc private func handleBackground() {
        backgrounded = true
        syncRunState()
    }

    @objc private func handleForeground() {
        backgrounded = false
        syncRunState()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        onScreen = window != nil
        if let window { attachTouchObserver(to: window) }
        syncRunState()
    }

    /// One observer per window, added lazily. Checking the window's own
    /// recognizers rather than keeping a registry means a rebuilt window
    /// cannot leave a stale entry behind.
    private func attachTouchObserver(to window: UIWindow) {
        let present = window.gestureRecognizers?.contains { $0 is AmbientTouchObserver } ?? false
        guard !present else { return }
        let observer = AmbientTouchObserver()
        observer.cancelsTouchesInView = false
        observer.delaysTouchesBegan = false
        observer.delaysTouchesEnded = false
        window.addGestureRecognizer(observer)
    }

    /// The single place `isPaused` is decided, so the three reasons to stop —
    /// off screen, backgrounded, Reduce Motion — cannot contradict each other.
    private func syncRunState() {
        let visible = onScreen && !backgrounded

        if visible && animated {
            enableSetNeedsDisplay = false
            isPaused = false
            if !counted {
                counted = true
                AmbientMetalStats.shared.began()
            }
            return
        }

        isPaused = true
        if counted {
            counted = false
            AmbientMetalStats.shared.ended()
        }

        // Reduce Motion still wants the light, just parked: one draw, no loop.
        if visible {
            enableSetNeedsDisplay = true
            setNeedsDisplay()
        } else {
            enableSetNeedsDisplay = false
        }
    }

    /// Pixels per point for this view right now. Derived from the drawable
    /// rather than trusted from `contentScaleFactor`, which lies before the
    /// view has a window.
    private var pointScale: Float {
        guard bounds.width > 0, drawableSize.width > 0 else {
            return Float(contentScaleFactor)
        }
        return Float(drawableSize.width / bounds.width)
    }

    override func draw(_ rect: CGRect) {
        guard let metal = MetalAmbient.context,
              let descriptor = currentRenderPassDescriptor,
              let drawable = currentDrawable,
              let commands = metal.queue.makeCommandBuffer(),
              let encoder = commands.makeRenderCommandEncoder(descriptor: descriptor)
        else { return }

        var frame = uniforms
        frame.resolution = SIMD2<Float>(Float(drawableSize.width), Float(drawableSize.height))

        // Points to pixels, resolved here rather than in updateUIView. A view
        // that is not in a window yet can still report contentScaleFactor 1,
        // so the grid drew at a third of its pitch and snapped to the right
        // one whenever SwiftUI next happened to update it. The drawable and
        // the bounds are both correct by the time anything is drawn.
        let scale = pointScale
        frame.spacing = uniforms.spacing * scale
        frame.dotRadius = uniforms.dotRadius * scale
        frame.pixelsPerPoint = scale

        // Where this view currently sits on screen. Sent every frame rather
        // than cached, because the whole point is that it is allowed to move.
        let corner = convert(CGPoint.zero, to: nil)
        frame.origin = SIMD2<Float>(Float(corner.x) * scale, Float(corner.y) * scale)
        frame.time = animated ? Float(CACurrentMediaTime() - MetalAmbient.epoch) : 0

        var ripples = [SIMD4<Float>](repeating: .zero, count: DotField.maxRipples)
        frame.rippleCount = Int32(fillRipples(&ripples))

        // Both are under 4KB, so setFragmentBytes copies straight into the
        // command buffer — no MTLBuffer to allocate or keep alive.
        encoder.setRenderPipelineState(metal.pipeline)
        encoder.setFragmentBytes(&frame, length: MemoryLayout<AmbientUniforms>.stride, index: 0)
        encoder.setFragmentBytes(&ripples,
                                 length: MemoryLayout<SIMD4<Float>>.stride * DotField.maxRipples,
                                 index: 1)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()

        commands.present(drawable)
        commands.commit()

        #if DEBUG
        AmbientMetalStats.shared.recordDraw()
        #endif
    }

    /// Converts live touches from window space into this view's pixels.
    private func fillRipples(_ buffer: inout [SIMD4<Float>]) -> Int {
        guard uniforms.dotStrength > 0, animated else { return 0 }

        let now = CACurrentMediaTime()
        let live = AmbientTouchStore.shared.live(at: now)
        let scale = pointScale
        var count = 0

        // Straight to window pixels. The shader works in window space too, so
        // there is nothing to convert into this view's coordinates any more.
        for ripple in live where count < DotField.maxRipples {
            buffer[count] = SIMD4<Float>(Float(ripple.window.x) * scale,
                                         Float(ripple.window.y) * scale,
                                         Float(now - ripple.started),
                                         1)
            count += 1
        }

        return count
    }
}

// MARK: - SwiftUI bridge

private struct MetalCanvasLayer: UIViewRepresentable {
    var intensity: Double
    var animated: Bool
    var dots: Bool
    var showsField: Bool

    func makeUIView(context: Context) -> AmbientMetalView {
        AmbientMetalView(metal: MetalAmbient.context, transparent: !showsField)
    }

    func updateUIView(_ view: AmbientMetalView, context: Context) {
        let traits = view.traitCollection

        view.uniforms.intensity = Float(intensity)
        view.uniforms.colorA = Self.rgba(Palette.accent, traits)
        view.uniforms.colorB = Self.rgba(Palette.gold, traits)
        view.uniforms.colorC = Self.rgba(Palette.success, traits)
        view.uniforms.background = Self.rgba(DotField.ground, traits)
        // textPrimary, not textSecondary: the reference's dots are neutral and
        // reach 65% white, which secondary cannot get to in either scheme.
        view.uniforms.dotColor = Self.rgba(Palette.textPrimary, traits)
        view.uniforms.fieldStrength = showsField ? 1 : 0
        view.uniforms.dotStrength = dots ? DotField.strength(for: traits) : 0
        // In points. draw(_:) scales them to pixels, where the real factor is
        // knowable.
        view.uniforms.spacing = Float(DotField.spacing)
        view.uniforms.dotRadius = Float(DotField.radius)
        view.animated = animated
    }

    /// Resolves against the view's own traits rather than UITraitCollection.current,
    /// so the field follows light/dark without a second source of truth.
    private static func rgba(_ color: Color, _ traits: UITraitCollection) -> SIMD4<Float> {
        let resolved = UIColor(color).resolvedColor(with: traits)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        _ = resolved.getRed(&r, green: &g, blue: &b, alpha: &a)
        return SIMD4<Float>(Float(r), Float(g), Float(b), Float(a))
    }
}

/// Stands in for `AmbientCanvas`, falling back to it when Metal is unavailable.
/// `dots: false` on any screen where the student is working a question.
struct MetalAmbientCanvas: View {
    var intensity: Double = DotField.fieldGain
    var dots: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if MetalAmbient.context == nil {
            AmbientCanvas()
        } else {
            MetalCanvasLayer(intensity: intensity,
                             animated: !reduceMotion,
                             dots: dots,
                             showsField: true)
                .ignoresSafeArea()
                .accessibilityHidden(true)
        }
    }
}

/// Dots alone, over whatever is already behind them. For onboarding and the
/// consent gate, which own their backdrop and only want the texture.
struct MetalDotsOverlay: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if MetalAmbient.context != nil {
            MetalCanvasLayer(intensity: DotField.fieldGain,
                             animated: !reduceMotion,
                             dots: true,
                             showsField: false)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

#if DEBUG
/// Debug-only readout, so a device run produces a number rather than an
/// impression — and so a silent fall back to `AmbientCanvas` is visible
/// instead of looking like a Metal field that happens to be identical.
struct AmbientMetalReadout: View {
    var body: some View {
        // Samples on its own schedule rather than observing. Nothing the
        // canvas does can invalidate a view through this.
        TimelineView(.periodic(from: Date(), by: 1)) { _ in
            Text(label)
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundStyle(Palette.textSecondary.opacity(0.55))
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(Palette.card.opacity(0.6))
                )
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var label: String {
        guard MetalAmbient.context != nil else { return "CPU fallback" }
        let stats = AmbientMetalStats.shared
        return "Metal ×\(stats.running) · \(stats.drawsPerSecond)/s"
    }
}
#endif
