#include <metal_stdlib>
#include "ShaderTypes.h"

using namespace metal;

/// Turns the outline of a legend into the distance to its edge, negative inside, so the printing stays
/// sharp at any size.
kernel void bakeLegend(texture2d_array<float, access::write> legends [[texture(TextureIndexLegends)]],
                       constant LegendUniforms &uniforms [[buffer(BufferIndexUniforms)]],
                       const device float4 *segments [[buffer(BufferIndexSegments)]],
                       uint2 position [[thread_position_in_grid]])
{
    float2 point = (float2(position) + 0.5) / LegendTexelsPerMillimeter;
    float nearest = INFINITY;
    int winding = 0;

    for (uint i = 0; i < uniforms.segmentCount; i++) {
        float2 start = segments[i].xy;
        float2 end = segments[i].zw;
        float2 along = end - start;
        float2 offset = point - start;
        float2 miss = offset - along * saturate(dot(offset, along) / dot(along, along));
        nearest = min(nearest, dot(miss, miss));

        float side = along.x * offset.y - along.y * offset.x;
        if (start.y <= point.y && end.y > point.y && side > 0.0) {
            winding++;
        } else if (start.y > point.y && end.y <= point.y && side < 0.0) {
            winding--;
        }
    }

    float distance = min(sqrt(nearest), 10.0);
    legends.write(float4(winding != 0 ? -distance : distance), position, uniforms.slice);
}
