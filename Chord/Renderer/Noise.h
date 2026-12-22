#ifndef Noise_h
#define Noise_h

#include <metal_stdlib>

using namespace metal;

/// Two uniform values in 0…1 for every lattice point, without the banding of sine hashes: pcg2d, by Jarzynski and
/// Olano (JCGT, 2020).
static inline float2 hash(int2 cell, uint seed)
{
    uint2 v = uint2(cell) + uint2(seed * 7919u, seed * 104729u);
    v = v * 1664525u + 1013904223u;
    v.x += v.y * 1664525u;
    v.y += v.x * 1664525u;
    v ^= v >> 16u;
    v.x += v.y * 1664525u;
    v.y += v.x * 1664525u;
    v ^= v >> 16u;
    return float2(v) * (1.0 / 4294967296.0);
}

/// A random slope at every point of a lattice, blended in between.
static float2 randomTilt(float2 point, uint seed)
{
    float2 base = floor(point);
    float2 f = point - base;
    float2 u = f * f * (3.0 - 2.0 * f);
    int2 cell = int2(base);
    float2 below = mix(hash(cell, seed), hash(cell + int2(1, 0), seed), u.x);
    float2 above = mix(hash(cell + int2(0, 1), seed), hash(cell + int2(1, 1), seed), u.x);
    return mix(below, above, u.y) - 0.5;
}

struct Grain {
    float frequency;
    float slope;
    float2 heading;
};

/// A mould leaves a fine tooth on plastic, most of it too small to make out: what the eye gets is a surface that tilts a
/// little differently at every point. Pixels larger than the tooth average it away.
template <size_t count>
static float2 grainSlope(constant Grain (&grains)[count], float2 point, float pixelsPerMillimeter)
{
    float2 slope = 0.0;
    for (Grain grain : grains) {
        float visible = saturate((pixelsPerMillimeter / grain.frequency - 0.25) / 0.75);
        if (visible <= 0.0) {
            continue;
        }
        float2x2 turn = float2x2(grain.heading, float2(-grain.heading.y, grain.heading.x));
        slope += randomTilt(turn * point * grain.frequency, uint(grain.frequency)) * (grain.slope * visible);
    }
    return slope;
}

#endif
