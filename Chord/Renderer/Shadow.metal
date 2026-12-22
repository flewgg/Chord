#include <metal_stdlib>
#include "Light.h"
#include "Shape.h"
#include "ShaderTypes.h"

using namespace metal;

/// Finds how far it is to the block from a point on the desk, or infinity.
static float distanceToBlock(float2 point, float2 heading)
{
    float travelled = 0.0;
    for (int step = 0; step < 48 && travelled < 100.0; step++) {
        float distance = blockOutline(point + heading * travelled);
        if (distance < 0.01) {
            return travelled;
        }
        travelled += distance;
    }
    return INFINITY;
}

/// Adds up the light that reaches the desk around the block. It is the same from wherever you look, so once
/// is enough. It is next to what the desk would get without a block on it.
kernel void bakeShadow(texture2d<float, access::write> shadow [[texture(TextureIndexShadow)]],
                       constant BlockUniforms &uniforms [[buffer(BufferIndexUniforms)]],
                       uint2 position [[thread_position_in_grid]])
{
    constexpr int headings = 72;
    constexpr int heights = 24;
    constexpr float heightStep = M_PI_2_F / heights;

    float2 point = (float2(position) + 0.5) / ShadowTexelsPerMillimeter - uniforms.windowSize * 0.5;
    // Under the block it carries on from the edge, so that nothing dark or light leaks out when filtered.
    for (int i = 0; i < 3; i++) {
        point += outlineNormal(point) * max(0.02 - blockOutline(point), 0.0);
    }
    float3 onDesk = float3(point, -blockThickness);

    float whole = 0.0;
    float direct = 0.0;
    for (int i = 0; i < headings; i++) {
        float turn = (i + 0.5) * 2.0 * M_PI_F / headings;
        float2 heading = float2(cos(turn), sin(turn));
        float distance = distanceToBlock(point, heading);
        // From straight up to the upper edge of the block.
        float horizon = isinf(distance) ? M_PI_2_F : atan2(distance, blockThickness);

        for (int j = 0; j < heights; j++) {
            float angle = (j + 0.5) * heightStep;
            float3 direction = float3(heading * sin(angle), cos(angle));
            float weight = sin(angle) * cos(angle);
            float light = dot(roomRadiance(onDesk, direction), 1.0 / 3.0) * weight;
            float open = saturate((horizon - angle) / heightStep + 0.5);
            whole += light;
            // What the block hides it makes up for in part: its white sides hand on the light that falls on them.
            direct += light * mix(0.42, 1.0, open);
        }
    }
    shadow.write(float4(direct / whole), position);
}
