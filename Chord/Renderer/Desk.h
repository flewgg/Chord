#ifndef Desk_h
#define Desk_h

#include "Light.h"
#include "Noise.h"
#include "Shape.h"

/// Taken to be a middling grey, as there is no telling what is on the desktop.
constant float3 deskColor = float3(0.45);

/// How much of its light a point on the desk still gets, next to the block.
static float deskLight(float2 point, texture2d<float> shadow, constant BlockUniforms &uniforms)
{
    constexpr sampler linear(filter::linear, address::clamp_to_edge);
    float2 texel = (point + uniforms.windowSize * 0.5) * ShadowTexelsPerMillimeter;
    return shadow.sample(linear, texel / float2(shadow.get_width(), shadow.get_height())).r;
}

/// What the sides and their edges see of the desk, in the shadow of the block itself.
static inline float3 deskRadiance(float3 point, float3 normal, texture2d<float> shadow, constant BlockUniforms &uniforms)
{
    float2 seen = point.xy + normalize(normal.xy) * (0.3 + (point.z + blockThickness) * 0.6);
    return deskColor * diffuseLight(float3(seen, -blockThickness), float3(0.0, 0.0, 1.0)) * deskLight(seen, shadow, uniforms);
}

/// Where the line of sight through a point at the height of the top meets the desk.
static inline float2 onDesk(float2 point, constant BlockUniforms &uniforms)
{
    return point + (point - uniforms.eye.xy) * (blockThickness / uniforms.eye.z);
}

/// The desktop is blended with encoded values, so the shadow is encoded too. It ends before the window does,
/// and a grain finer than the display can show keeps its long tail from breaking up into bands.
static inline float shadeOpacity(float2 point, uint2 pixel, texture2d<float> shadow, constant BlockUniforms &uniforms)
{
    float2 toEdge = uniforms.windowSize * 0.5 - abs(point);
    float fade = smoothstep(0.0, 10.0, min(toEdge.x, toEdge.y));
    float light = min(deskLight(onDesk(point, uniforms), shadow, uniforms), 1.0);
    float shade = (1.0 - pow(light, 1.0 / 2.2)) * fade;
    float2 noise = hash(int2(pixel), 21u);
    return shade + (noise.x - noise.y) * min(shade, 1.0 / 255.0);
}

#endif
