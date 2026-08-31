//
//  Ambient.metal
//  LCVI DECA Study App
//
//  The light field, computed per pixel instead of blurred and cached.
//
//  This is an experiment, not the shipping path. `AmbientCanvas` draws three
//  blurred circles and animates only their offset, so Core Animation rasterises
//  once and moves a cached texture — nearly free, and what ships. This file
//  asks what the same scene costs when every pixel is evaluated on the GPU.
//
//  The one thing it can do that the cached version cannot is dither. A 70pt
//  blur across a dark canvas is a very shallow gradient, and 8-bit output
//  quantises it into visible rings on an OLED at low brightness. A quarter-LSB
//  of noise added before quantisation breaks the rings up. That is the whole
//  visual argument for doing this in Metal.
//
//  Kept in step by hand with `AmbientUniforms` in MetalAmbientCanvas.swift —
//  same fields, same order. Nothing checks this for you.
//

#include <metal_stdlib>
using namespace metal;

struct AmbientUniforms {
    float2 resolution;
    float  time;
    float  intensity;
    float4 colorA;
    float4 colorB;
    float4 colorC;
    float4 background;
};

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
                                 constant AmbientUniforms &u [[buffer(0)]]) {
    float2 uv = pos.xy / u.resolution;

    // Work in aspect-corrected space so the pools stay round rather than
    // stretching with the screen.
    float aspect = u.resolution.x / max(u.resolution.y, 1.0);
    float2 p = float2(uv.x * aspect, uv.y);

    // The same half-minute cycle AmbientCanvas uses, phase-offset per pool.
    float t = u.time;
    float2 cA = float2(0.18 * aspect + 0.020 * sin(t * 0.24), 0.10 + 0.018 * cos(t * 0.19));
    float2 cB = float2(0.82 * aspect + 0.018 * cos(t * 0.21), 0.88 + 0.020 * sin(t * 0.17));
    float2 cC = float2(0.86 * aspect + 0.016 * sin(t * 0.15), 0.14 + 0.016 * cos(t * 0.23));

    float3 c = u.background.rgb;
    c += u.colorA.rgb * pool(p, cA, 0.46) * u.intensity;
    c += u.colorB.rgb * pool(p, cB, 0.36) * u.intensity;
    c += u.colorC.rgb * pool(p, cC, 0.32) * u.intensity;

    // Ordered-ish hash dither, a quarter of a least-significant bit either way.
    // Applied before the framebuffer quantises to 8 bits per channel.
    float n = fract(sin(dot(pos.xy, float2(12.9898, 78.233))) * 43758.5453);
    c += (n - 0.5) / 255.0;

    return float4(c, 1.0);
}
