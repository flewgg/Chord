#include <metal_stdlib>
#include "Shape.h"
#include "ShaderTypes.h"
#include "Soft.h"

using namespace metal;

struct BoardVertexOut {
    float4 position [[position]];
    /// From the middle of the shape, along its own sides.
    float2 offset;
    uint shape [[flat]];
    uint slice [[render_target_array_index]];
};

vertex BoardVertexOut boardVertex(uint vertexID [[vertex_id]], uint shapeID [[instance_id]],
                                  const device BoardShape *shapes [[buffer(BufferIndexShapes)]])
{
    BoardShape shape = shapes[shapeID];
    float2 corner = float2((vertexID & 1) ? 1.0 : -1.0, (vertexID & 2) ? 1.0 : -1.0);
    BoardVertexOut out;
    out.offset = corner * (shape.halfSize + shape.blur * 1.5);
    float2 across = float2(-shape.heading.y, shape.heading.x);
    float2 point = shape.center + shape.heading * out.offset.x + across * out.offset.y;
    out.position = float4(point * 2.0 / float2(BlockWidth, BlockHeight), 0.0, 1.0);
    out.shape = shapeID;
    out.slice = shape.slice;
    return out;
}

fragment float4 boardFragment(BoardVertexOut in [[stage_in]], const device BoardShape *shapes [[buffer(BufferIndexShapes)]])
{
    BoardShape shape = shapes[in.shape];
    float2 outside = abs(in.offset) - shape.halfSize + shape.corner;
    float distance = continuousCorner(outside, shape.corner, shape.exponent);
    float cover = within(distance, shape.blur) * shape.color.a;

    float2 outward = max(outside.x, outside.y) > 0.0 ? normalize(max(outside, 0.0)) : float2(step(outside.yx, outside));
    outward *= sign(in.offset);
    outward = outward.x * shape.heading + outward.y * float2(-shape.heading.y, shape.heading.x);
    float light = 1.0 + shape.lean * dot(outward, float2(-0.55, 0.83));
    return float4(shape.color.rgb * light * cover, cover);
}
