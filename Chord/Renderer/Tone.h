#ifndef Tone_h
#define Tone_h

#include <metal_stdlib>

using namespace metal;

static inline float3 rolledOff(float3 light)
{
    float3 excess = max(light - 0.82, 0.0);
    return min(light, 0.82) + excess / (1.0 + excess * 4.5);
}

/// The desktop is blended with encoded values. Highlights roll off instead of clipping. If red, green and blue did so on
/// their own, everything bright would turn white, and if they only did so together, nothing would seem to glow.
static inline float3 encoded(float3 color)
{
    float brightest = max(max3(color.r, color.g, color.b), 1e-4);
    color = mix(rolledOff(color), color * (rolledOff(brightest) / brightest), 0.65);
    return select(1.055 * pow(color, 1.0 / 2.4) - 0.055, color * 12.92, color <= 0.0031308);
}

#endif
