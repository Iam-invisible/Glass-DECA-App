//
//  Ambient.metal
//  LCVI DECA Study App
//
//  The dot field, in one fragment shader.
//
//  The drifting pools no longer paint coloured light. They drive the
//  brightness of a monochrome dot grid instead: five soft blobs wander behind
//  the screen, and a dot lights up and swells as one passes under it. Most of
//  the grid sits near invisible, which is what makes the lit cloud read as a
//  shape rather than as a texture with a gradient over it.
//
//  Measured off the reference recording rather than guessed: grid pitch 16pt,
//  dots neutral grey with no colour cast at all, peak 165/255 with a 3px
//  full-width-half-maximum, and a background of exactly zero. Both the size
//  and the brightness of a dot track the field — that pairing is what the
//  reference does and what a brightness-only ramp fails to reproduce.
//
//  Touches still shed ripples that warp the grid and light the dots they
//  cross, layered on top of the drift.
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
/// Subtracted from the summed pools before shaping. See dotField.
constant float kFieldFloor   = 1.2;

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
    return exp(-d * d * 2.0);
}

/// How lit the dot grid is at this point, before ripples.
///
/// Five pools rather than three: three read as three blobs, five overlap into
/// a cloud that keeps changing shape without any one of them being legible as
/// a circle. They are cheap — one exp each — and cost the same per pixel
/// however tight the grid is.
///
/// The floor subtraction is the part that matters. Broad pools give the one
/// connected cloud the reference has, but five broad pools overlap everywhere
/// and the sum never comes near zero, so every dot ends up lit and the cloud
/// loses its edge. Subtracting a floor lets the pools stay broad and still
/// bottom out. Fitting without it drove the exponent to the end of its range
/// trying to manufacture contrast the field did not have.
///
/// floor, gain and the exponent were fitted against the reference recording's
/// per-dot brightness distribution — its median, 75th, 90th, 99th and peak,
/// sampled at the grid centres — not chosen by eye.
static inline float dotField(float2 p, float aspect, float t, float gain) {
    float f = 0.0;
    f += pool(p, float2(0.22 * aspect + 0.10 * sin(t * 0.13), 0.24 + 0.08 * cos(t * 0.11)), 0.483);
    f += pool(p, float2(0.78 * aspect + 0.09 * cos(t * 0.10), 0.34 + 0.09 * sin(t * 0.14)), 0.414);
    f += pool(p, float2(0.50 * aspect + 0.11 * sin(t * 0.08), 0.64 + 0.07 * cos(t * 0.12)), 0.529);
    f += pool(p, float2(0.30 * aspect + 0.08 * cos(t * 0.15), 0.80 + 0.08 * sin(t * 0.09)), 0.391);
    f += pool(p, float2(0.86 * aspect + 0.07 * sin(t * 0.12), 0.86 + 0.06 * cos(t * 0.16)), 0.345);

    return pow(saturate(max(f - kFieldFloor, 0.0) * gain), 3.5);
}

fragment float4 ambient_fragment(float4 pos [[position]],
                                 constant AmbientUniforms &u [[buffer(0)]],
                                 constant float4 *ripples [[buffer(1)]]) {
    float3 c = u.background.rgb;
    float  alpha = u.fieldStrength;

    if (u.dotStrength > 0.0) {
        float2 uv = pos.xy / u.resolution;
        float aspect = u.resolution.x / max(u.resolution.y, 1.0);
        float2 p = float2(uv.x * aspect, uv.y);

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

        // Drift plus whatever a passing ripple adds.
        float level = saturate(dotField(p, aspect, u.time, u.intensity) + lift);

        // Nearest grid centre, then how far this pixel is from it.
        float2 cell = round(q / u.spacing) * u.spacing;
        float  toCentre = length(q - cell);

        // Size and brightness both track the level. A dot at rest is a third
        // of its lit size, which is why the dark grid reads as almost nothing
        // instead of as a dimmed pattern.
        float radius = u.dotRadius * (0.30 + 0.70 * level);
        float mask = 1.0 - smoothstep(radius - 0.8, radius + 0.8, toCentre);
        float ink = min(mask * level * u.dotStrength, 1.0);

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
    // before the framebuffer quantises to 8 bits. Only the opaque path needs
    // it; the overlay has no ground of its own to band.
    if (u.fieldStrength > 0.0) {
        float n = fract(sin(dot(pos.xy, float2(12.9898, 78.233))) * 43758.5453);
        c += (n - 0.5) / 255.0;
    }

    return float4(c, alpha);
}
