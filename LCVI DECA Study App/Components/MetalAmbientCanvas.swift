//
//  MetalAmbientCanvas.swift
//  LCVI DECA Study App
//
//  An experiment: the ambient light field rendered by a Metal fragment shader.
//
//  Nothing in the app calls this. It exists to answer whether Metal is workable
//  on a 16.4 floor, and it is — SwiftUI's `colorEffect`/`layerEffect` wrappers
//  need iOS 17, but Metal itself has been there since iOS 8 and the iPhone 8's
//  A11 is a Metal 2 part. What 17 took away was the convenience, not the GPU.
//
//  Three things here are the actual lesson, and each was a decision:
//
//  1. It subclasses MTKView and overrides `draw(_:)` rather than conforming to
//     MTKViewDelegate. The target sets SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor
//     (§8.21), so a delegate's nonisolated `draw(in:)` cannot see this type's
//     own stored properties without scattering `nonisolated` through it. UIView's
//     `draw(_:)` is already main-actor, so the subclass path stays consistent.
//     Apple documents both; only one of them is quiet under this build setting.
//
//  2. It degrades. No Metal device, no shader library, no pipeline — any of
//     those and `MetalAmbient.context` is nil and the view returns the existing
//     `AmbientCanvas` instead. Same rule as every other optional path here.
//
//  3. The pixel format is .bgra8Unorm, not .bgra8Unorm_srgb, so the component
//     values written are the component values shown. Palette colours are read
//     out of UIKit already in sRGB; the _srgb format would convert them a
//     second time and lift the whole field.
//
//  Cost, which is the reason this is an experiment: AmbientCanvas blurs three
//  circles once and then only moves them. This evaluates every pixel of every
//  frame. It is capped at 30fps and pauses under Reduce Motion, and it is still
//  strictly more work than what it replaces. Measure on a real phone — an
//  iPhone 8 — before believing it is free.
//

import SwiftUI
import MetalKit
import QuartzCore

// Must match `AmbientUniforms` in Shaders/Ambient.metal — same fields, same
// order. Both sides land at 80 bytes: two floats, two floats, then four
// 16-byte-aligned vectors.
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
/// expensive to compile, so caching it is correct here — unlike a scaled font,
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

    private let started = CACurrentMediaTime()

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
        preferredFramesPerSecond = 30
        enableSetNeedsDisplay = false
        isPaused = false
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
        frame.time = Float(CACurrentMediaTime() - started)

        // Under 4KB, so setFragmentBytes copies it straight into the command
        // buffer and there is no MTLBuffer to allocate or keep alive.
        encoder.setRenderPipelineState(metal.pipeline)
        encoder.setFragmentBytes(&frame, length: MemoryLayout<AmbientUniforms>.stride, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()

        commands.present(drawable)
        commands.commit()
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

        // Reduce Motion keeps the light and parks it, matching AmbientCanvas.
        view.isPaused = !animated
        view.enableSetNeedsDisplay = !animated
        if !animated { view.setNeedsDisplay() }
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

/// Drop-in stand-in for `AmbientCanvas`, falling back to it when Metal is
/// unavailable. Not wired into `appCanvas()` — swap it in there to try it.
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
