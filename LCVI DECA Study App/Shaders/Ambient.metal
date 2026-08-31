//
//  Ambient.metal
//  LCVI DECA Study App
//
//  The dot field, in one fragment shader.
//
//  A monochrome grid of dots whose brightness is driven by a field that
//  morphs in place. Most of the grid sits near invisible; where the field
//  rises, dots light up and swell. Touches shed ripples on top of that.
//
//  The idle motion is measured, not invented. Tracking the reference
//  recording frame by frame showed something the eye does not report
//  reliably: the lit cloud never translates. Phase correlation over gaps
//  from 0.5s to 4s returns zero displacement at every gap. What moves is
//  brightness — an individual dot swings a mean of 30 levels of 255 in a
//  second, and the field decorrelates to r=0.5 in 0.4s.
//
//  That rules out drifting blobs, which is what this was before: pools on a
//  48-second period, features around 400pt across. Two orders of magnitude
//  too slow, and far too large. Sines that travel through each other morph in
//  place without any net translation, which is the behaviour the measurement
//  actually describes, and five of them cost less than the five exp calls
//  they replaced.
//
//  Fitted against the recording:
//    kFieldScale  spatial half-correlation 63px on a ~1px/pt capture
//    kFieldRate   per-dot change of 30 levels a second
//    floor/gain/exponent/strength   the per-dot brightness distribution,
//                 median 8, 75th 42, 90th 100, 99th 143, peak 165
//
//  Grid pitch is 16pt and the dots are neutral, both measured the same way.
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
/// Subtracted from the field before shaping, so most of the grid stays dark.
constant float kFieldFloor   = 0.45;
/// Spatial frequency. Fitted to the reference's 63px half-correlation width.
constant float kFieldScale   = 23.0;
/// Temporal frequency. Fitted to the reference's 30-levels-a-second per-dot
/// change. Raising this is what makes the field look busier when idle.
constant float kFieldRate    = 1.05;
/// Points per field unit. The field is measured in physical points rather
/// than in fractions of the view, so a view that resizes reveals more of the
/// same field instead of rescaling all of it. 852 keeps kFieldScale's fitted
/// meaning, since it was fitted against a screen that tall.
constant float kFieldUnit    = 852.0;
/// Centre of the radial term, in field units — a constant, so it cannot move
/// when a view's bounds change. Half of a 393x852 screen.
constant float2 kFieldCentre = float2(0.2306, 0.5);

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
    float  pixelsPerPoint;
    /// This view's top-left corner in window pixels. Everything spatial is
    /// computed against the window so that moving or resizing the view cannot
    /// move the pattern. See the fragment shader.
    float2 origin;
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

/// How lit the dot grid is at this point, before ripples.
///
/// Five sines travelling in different directions at incommensurate rates.
/// They interfere rather than translate, so the pattern reshapes itself
/// without sliding — which is what the reference does. The radial term stops
/// the other four reading as a plaid.
///
/// The floor subtraction is what keeps most of the grid dark. Without it the
/// field never comes near zero, every dot ends up faintly lit, and the
/// clusters lose their edges.
static inline float dotField(float2 p, float t, float gain) {
    float k = kFieldScale;
    float w = t * kFieldRate;

    float v  = sin(p.x * k * 1.00 + w * 1.00);
          v += sin(p.y * k * 0.87 - w * 1.31);
          v += sin((p.x + p.y) * k * 0.62 + w * 0.79);
          v += sin((p.x - p.y) * k * 0.74 - w * 1.11);
          v += sin(length(p - kFieldCentre) * k * 0.91 + w * 0.63);

    float f = v / 5.0 * 0.5 + 0.5;                 // 0…1
    return pow(saturate(max(f - kFieldFloor, 0.0) * gain), 1.25);
}

fragment float4 ambient_fragment(float4 pos [[position]],
                                 constant AmbientUniforms &u [[buffer(0)]],
                                 constant float4 *ripples [[buffer(1)]]) {
    float3 c = u.background.rgb;
    float  alpha = u.fieldStrength;

    if (u.dotStrength > 0.0) {
        // Everything spatial is computed in WINDOW pixels, not view pixels.
        //
        // pos.xy is relative to this view's own top-left corner, and that
        // corner moves: the canvas is a .background() under a bottom
        // safeAreaInset that then ignores the safe area, so an early layout
        // pass can place it at the safe-area origin and a later one at the
        // screen origin. Anchored to the view, the grid and the field both
        // jump by the top inset at that moment — which is the snap after a
        // tab transition, since .id(tab) makes every switch a fresh mount.
        //
        // Adding the view's window origin makes the pattern a property of the
        // screen instead. The view can be moved, resized or rebuilt and the
        // dots stay exactly where they were.
        float2 screenPos = pos.xy + u.origin;

        float2 p = screenPos / max(u.pixelsPerPoint * kFieldUnit, 1.0);

        float2 q = screenPos;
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
        float level = saturate(dotField(p, u.time, u.intensity) + lift);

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
