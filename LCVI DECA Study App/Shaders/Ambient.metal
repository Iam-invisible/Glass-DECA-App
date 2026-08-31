//
//  Ambient.metal
//  LCVI DECA Study App
//
//  The light field and the dot field, in one fragment shader.
//
//  Two things are drawn here and either can be switched off by a uniform:
//
//  - The light field: the three drifting pools AmbientCanvas used to blur.
//  - The dot field: a grid of quiet dots that the student's own touches push
//    around. Ripples expand from where a finger lands, warping the grid as
//    they pass and brightening the dots they cross.
//
//  The warp is applied to the sampling coordinate rather than to each dot, so
//  the cost is one ripple loop per pixel instead of a neighbourhood search per
//  dot. That distinction is what makes this affordable on an A11: warping
//  space is eight iterations, moving dots individually would have been eight
//  times a three-by-three cell search.
//
//  Ripples arrive as (x, y, age, strength) with age already in seconds,
//  computed CPU-side each frame. Passing age rather than a start time keeps
//  every view on its own clock and keeps float precision away from the
//  large-number end, where a shared epoch would have drifted after a few hours.
//
//  Kept in step with `AmbientUniforms` in MetalAmbientCanvas.swift —
//  same fields, same order. The static_assert below checks the size, so a
//  drift is a build error rather than a silent misread.
//

#include <metal_stdlib>
using namespace metal;

constant int   kMaxRipples   = 8;
/// How fast a ripple's crest travels outward, in pixels a second.
constant float kRippleSpeed  = 620.0;
/// Seconds from touch to fully faded.
constant float kRippleLife   = 1.6;
/// Thickness of the crest. Wider reads as a swell, narrower as a shockwave.
constant float kRippleWidth  = 120.0;
/// How far the crest drags the dot grid, in pixels.
constant float kRipplePush   = 26.0;

struct AmbientUniforms {
    float2 resolution;
    float  time;
    float  intensity;
    float4 colorA;
    float4 colorB;
    float4 colorC;
    float4 background;
    float4 dotColor;
    float  fieldStrength;
    float  dotStrength;
    float  spacing;
    float  dotRadius;
    int    rippleCount;
    float  pad0;
    float  pad1;
    float  pad2;
};

// The Swift side measures 128 bytes at alignment 16. A silent disagreement
// here would not fail to compile or crash — it would just feed the shader
// garbage from the wrong offsets, which is far harder to spot than a build
// error. So make it a build error.
static_assert(sizeof(AmbientUniforms) == 128, "AmbientUniforms must stay in step with MetalAmbientCanvas.swift");
static_assert(alignof(AmbientUniforms) == 16, "AmbientUniforms alignment must stay 16");

// A full-screen triangle from the vertex id alone — no vertex buffer, no
// geometry to manage. Three vertices at (-1,-1), (3,-1), (-1,3); the half
// that falls outside the clip volume is discarded, and what is left covers
// the viewport exactly.
vertex float4 ambient_vertex(uint vid [[vertex_id]]) {
    float2 p = float2(float((vid << 1) & 2), float(vid & 2));
    return float4(p * 2.0 - 1.0, 0.0, 1.0);
}

// Gaussian-ish falloff. exp(-d^2) has no hard edge to band against, which
// matters more here than matching .blur(radius:) exactly.
static inline float pool(float2 uv, float2 centre, float radius) {
    float d = length(uv - centre) / radius;
    return exp(-d * d * 2.2);
}

fragment float4 ambient_fragment(float4 pos [[position]],
                                 constant AmbientUniforms &u [[buffer(0)]],
                                 constant float4 *ripples [[buffer(1)]]) {
    float3 c = u.background.rgb;
    float  alpha = u.fieldStrength;

    // ---- light field -------------------------------------------------
    if (u.fieldStrength > 0.0) {
        float2 uv = pos.xy / u.resolution;
        float aspect = u.resolution.x / max(u.resolution.y, 1.0);
        float2 p = float2(uv.x * aspect, uv.y);

        float t = u.time;
        float2 cA = float2(0.18 * aspect + 0.020 * sin(t * 0.24), 0.10 + 0.018 * cos(t * 0.19));
        float2 cB = float2(0.82 * aspect + 0.018 * cos(t * 0.21), 0.88 + 0.020 * sin(t * 0.17));
        float2 cC = float2(0.86 * aspect + 0.016 * sin(t * 0.15), 0.14 + 0.016 * cos(t * 0.23));

        c += u.colorA.rgb * pool(p, cA, 0.46) * u.intensity;
        c += u.colorB.rgb * pool(p, cB, 0.36) * u.intensity;
        c += u.colorC.rgb * pool(p, cC, 0.32) * u.intensity;
    }

    // ---- dot field ---------------------------------------------------
    if (u.dotStrength > 0.0) {
        float2 q = pos.xy;
        float  lift = 0.0;

        // Warp the sampling coordinate through every live ripple. The loop is
        // bounded by rippleCount, which is uniform across the draw, so an
        // untouched screen pays nothing for this.
        for (int i = 0; i < kMaxRipples && i < u.rippleCount; i++) {
            float4 r = ripples[i];
            if (r.w <= 0.0) { continue; }

            float2 d = q - r.xy;
            float dist = length(d) + 1e-4;
            float crest = r.z * kRippleSpeed;
            float band = exp(-pow((dist - crest) / kRippleWidth, 2.0));
            float fade = max(0.0, 1.0 - r.z / kRippleLife);
            float amp = band * fade * r.w;

            q -= (d / dist) * amp * kRipplePush;
            lift += amp;
        }

        // Nearest grid centre, then how far this pixel is from it.
        float2 cell = round(q / u.spacing) * u.spacing;
        float  toCentre = length(q - cell);

        float radius = u.dotRadius * (1.0 + lift * 1.5);
        float mask = 1.0 - smoothstep(radius - 1.0, radius + 1.0, toCentre);
        float ink = u.dotStrength * mask * (0.6 + 0.9 * lift);

        ink = min(ink, 1.0);

        if (u.fieldStrength > 0.0) {
            // Opaque: the dots are painted into a field this shader owns.
            c = mix(c, u.dotColor.rgb, ink);
        } else {
            // Transparent overlay over SwiftUI content below. Blending is
            // straight rather than premultiplied, so the colour has to be the
            // dot's own — carrying the background through here would tint the
            // blend by whatever the field would have been.
            c = u.dotColor.rgb;
            alpha = ink;
        }
    }

    // Hash dither, a quarter of a least-significant bit either way, applied
    // before the framebuffer quantises to 8 bits. A 70pt-wide gradient bands
    // into visible rings on OLED at low brightness without it. Only the opaque
    // path needs it; the overlay has no gradient of its own to band.
    if (u.fieldStrength > 0.0) {
        float n = fract(sin(dot(pos.xy, float2(12.9898, 78.233))) * 43758.5453);
        c += (n - 0.5) / 255.0;
    }

    return float4(c, alpha);
}
