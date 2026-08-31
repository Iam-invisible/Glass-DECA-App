//
//  MetalAmbientCanvas.swift
//  LCVI DECA Study App
//
//  The ambient light field, rendered by a Metal fragment shader.
//
//  Wired into `appCanvas()`, so this is what sits behind every screen. It is
//  still an experiment: the question it exists to answer is whether an A11
//  can afford a per-pixel light field, and that is a question only an iPhone 8
//  can settle. Read the cost note at the bottom before deciding it is free.
//
//  Why this route at all: SwiftUI's shader entry points — colorEffect,
//  layerEffect, ShaderLibrary — are iOS 17, and the iPhone 8 tops out at 16.7.
//  Metal itself shipped in iOS 8 and the A11 is a Metal 2 part, so the GPU was
//  never out of reach. iOS 17 added the convenience, not the capability.
//
//  Four decisions worth not rediscovering:
//
//  1. It subclasses MTKView and overrides `draw(_:)` rather than conforming to
//     MTKViewDelegate. The target sets SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor
//     (§8.21), so a delegate's nonisolated `draw(in:)` cannot reach this type's
//     own stored properties without `nonisolated` scattered through it. UIView's
//     `draw(_:)` is already main-actor. Apple documents both paths; only one of
//     them is warning-free under this build setting.
//
//  2. It degrades. No Metal device, no shader library, no pipeline — any of
//     those and `MetalAmbient.context` is nil and `AmbientCanvas` renders
//     instead. Same rule as every other optional path in the app.
//
//  3. The pixel format is .bgra8Unorm, not .bgra8Unorm_srgb, so the component
//     values written are the values shown. Palette colours come out of UIKit
//     already in sRGB; the _srgb format would convert a second time and lift
//     the whole field.
//
//  4. It pauses aggressively, and this is load-bearing rather than tidy.
//     `appCanvas()` is applied at 28 call sites, so a pushed screen leaves the
//     one beneath it alive — without pausing, an A11 would be driving several
//     full-screen shaders at once and the measurement would be of the wrong
//     thing. It also pauses on background, where drawing is a GPU-access fault
//     waiting to happen rather than merely wasteful.
//
//  Cost, plainly: `AmbientCanvas` blurs three circles once and animates only
//  their offset, so Core Animation caches the raster and moves it — very nearly
//  free. This evaluates every pixel of every frame. It is capped at 30fps and
//  parks under Reduce Motion, and it is still strictly more work than what it
//  replaces. The DEBUG readout exists so that trade shows up as a number.
//

import SwiftUI
import MetalKit
import QuartzCore
// Explicitly, because of SWIFT_UPCOMING_FEATURE_MEMBER_IMPORT_VISIBILITY —
// @Published does not come along with SwiftUI here (§8.1).
import Combine

// Must match `AmbientUniforms` in Shaders/Ambient.metal — same fields, same
// order. Both sides land at 80 bytes: two floats, two floats, then four
// 16-byte-aligned vectors. Nothing checks this for you.
struct AmbientUniforms {
    var resolution: SIMD2<Float>
    var time: Float
    var intensity: Float
    var colorA: SIMD4<Float>
    var colorB: SIMD4<Float>
    var colorC: SIMD4<Float>
    var background: SIMD4<Float>
}

/// Device, queue and pipeline, built once. A pipeline state is immutable and
/// expensive to compile, so caching it is correct — unlike a scaled font,
/// which is the cache that bites (§8.7).
enum MetalAmbient {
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
        descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm

        guard let pipeline = try? device.makeRenderPipelineState(descriptor: descriptor) else {
            return nil
        }
        return Context(device: device, queue: queue, pipeline: pipeline)
    }()
}

/// What the DEBUG readout shows. Published once a second rather than per frame,
/// because a HUD that invalidates SwiftUI 30 times a second would be measuring
/// its own overhead.
final class AmbientMetalStats: ObservableObject {
    static let shared = AmbientMetalStats()

    /// Total draws a second across every live view — not per view. Two views
    /// running at 30 reads as 60, which is the point: stacked canvases are the
    /// failure mode worth seeing.
    @Published private(set) var drawsPerSecond: Int = 0
    /// How many views are currently driving a display link.
    @Published private(set) var running: Int = 0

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

final class AmbientMetalView: MTKView {
    var uniforms = AmbientUniforms(
        resolution: SIMD2<Float>(1, 1),
        time: 0,
        intensity: 0.11,
        colorA: SIMD4<Float>(repeating: 0),
        colorB: SIMD4<Float>(repeating: 0),
        colorC: SIMD4<Float>(repeating: 0),
        background: SIMD4<Float>(repeating: 0)
    )

    /// False under Reduce Motion — the light stays, the drift stops.
    var animated = true {
        didSet { if animated != oldValue { syncRunState() } }
    }

    private let started = CACurrentMediaTime()
    private var onScreen = false
    private var backgrounded = false
    private var counted = false

    init(metal: MetalAmbient.Context?) {
        super.init(frame: .zero, device: metal?.device)
        configure()
    }

    required init(coder: NSCoder) {
        super.init(coder: coder)
        configure()
    }

    private func configure() {
        colorPixelFormat = .bgra8Unorm
        framebufferOnly = true
        isOpaque = true
        // 30 rather than 60: the drift is a half-minute cycle, so the extra
        // frames buy nothing anyone can see and cost an A11 twice the work.
        preferredFramesPerSecond = 30
        isPaused = true
        enableSetNeedsDisplay = false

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
        syncRunState()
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

    override func draw(_ rect: CGRect) {
        guard let metal = MetalAmbient.context,
              let descriptor = currentRenderPassDescriptor,
              let drawable = currentDrawable,
              let commands = metal.queue.makeCommandBuffer(),
              let encoder = commands.makeRenderCommandEncoder(descriptor: descriptor)
        else { return }

        var frame = uniforms
        frame.resolution = SIMD2<Float>(Float(drawableSize.width), Float(drawableSize.height))
        frame.time = animated ? Float(CACurrentMediaTime() - started) : 0

        // Under 4KB, so setFragmentBytes copies straight into the command
        // buffer — no MTLBuffer to allocate or keep alive.
        encoder.setRenderPipelineState(metal.pipeline)
        encoder.setFragmentBytes(&frame, length: MemoryLayout<AmbientUniforms>.stride, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()

        commands.present(drawable)
        commands.commit()

        #if DEBUG
        AmbientMetalStats.shared.recordDraw()
        #endif
    }
}

private struct MetalAmbientLayer: UIViewRepresentable {
    var intensity: Double
    var animated: Bool

    func makeUIView(context: Context) -> AmbientMetalView {
        AmbientMetalView(metal: MetalAmbient.context)
    }

    func updateUIView(_ view: AmbientMetalView, context: Context) {
        let traits = view.traitCollection
        view.uniforms.intensity = Float(intensity)
        view.uniforms.colorA = Self.rgba(Palette.accent, traits)
        view.uniforms.colorB = Self.rgba(Palette.gold, traits)
        view.uniforms.colorC = Self.rgba(Palette.success, traits)
        view.uniforms.background = Self.rgba(Palette.canvas, traits)
        view.animated = animated
    }

    /// Resolves against the view's own traits rather than UITraitCollection.current,
    /// so the light field follows light/dark without a second source of truth.
    private static func rgba(_ color: Color, _ traits: UITraitCollection) -> SIMD4<Float> {
        let resolved = UIColor(color).resolvedColor(with: traits)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        _ = resolved.getRed(&r, green: &g, blue: &b, alpha: &a)
        return SIMD4<Float>(Float(r), Float(g), Float(b), Float(a))
    }
}

/// Stands in for `AmbientCanvas`, falling back to it when Metal is unavailable.
struct MetalAmbientCanvas: View {
    var intensity: Double = 0.11

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if MetalAmbient.context == nil {
            AmbientCanvas()
        } else {
            MetalAmbientLayer(intensity: intensity, animated: !reduceMotion)
                .ignoresSafeArea()
                .accessibilityHidden(true)
        }
    }
}

#if DEBUG
/// Debug-only readout, so a device run produces a number rather than an
/// impression — and so a silent fall back to `AmbientCanvas` is visible
/// instead of looking like a Metal field that happens to be identical.
struct AmbientMetalReadout: View {
    @StateObject private var stats = AmbientMetalStats.shared

    var body: some View {
        Text(label)
            .font(.system(size: 9, weight: .semibold, design: .monospaced))
            .foregroundStyle(Palette.textSecondary.opacity(0.55))
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(Palette.card.opacity(0.6))
            )
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var label: String {
        guard MetalAmbient.context != nil else { return "CPU fallback" }
        return "Metal ×\(stats.running) · \(stats.drawsPerSecond)/s"
    }
}
#endif
