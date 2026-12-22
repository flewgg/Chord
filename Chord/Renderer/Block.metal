#include <metal_stdlib>
#include "Backlight.h"
#include "Case.h"
#include "Desk.h"
#include "Display.h"
#include "Keycap.h"
#include "Shape.h"
#include "ShaderTypes.h"
#include "Tone.h"

using namespace metal;

struct BlockVertexOut {
    float4 position [[position]];
    float2 point;
};

vertex BlockVertexOut blockVertex(uint vertexID [[vertex_id]],
                                  constant BlockUniforms &uniforms [[buffer(BufferIndexUniforms)]])
{
    float2 unit = float2((vertexID & 1) ? 1.0 : -1.0, (vertexID & 2) ? 1.0 : -1.0);
    BlockVertexOut out;
    out.position = float4(unit, 0.0, 1.0);
    out.point = unit * uniforms.windowSize * 0.5;
    return out;
}

/// The sides run almost along the line of sight, too close to it to be walked up to. But they are straight,
/// so where the ray meets one follows from how far it is from the block at the top and at the bottom.
static float3 onSide(float3 point, float3 direction)
{
    float3 bottom = point + direction * ((-blockThickness - point.z) / direction.z);
    float above = max(blockOutline(point.xy), 0.0);
    float below = blockOutline(bottom.xy);
    return below < 0.0 ? mix(point, bottom, above / (above - below)) : bottom;
}

/// What is seen of the block at one pixel.
static Look lookAt(float2 at, constant BlockUniforms &uniforms, constant KeyState *keys, constant uint *dots,
                   texture2d_array<float> legends, texture2d<float> shadow, texture2d_array<float> board)
{
    float3 toSurface = float3(at, 0.0) - uniforms.eye;
    uint index = nearestKey(at, keys);
    KeyState key = keys[index];

    // Most of the block is flat and needs no search. Only edges need more than one sample.
    constexpr float margin = 0.6;
    float toOutline = blockOutline(at);
    float toKey = keyOutline(at, key);
    float toTray = trayOutline(at);
    bool isKeyTop = toKey < -margin;
    bool isDeck = toTray > margin && toOutline < -blockEdge - 0.1;
    bool isTrayFloor = toKey > wellGap + margin && toTray < -trayStep - 0.1;
    bool isSmooth = isKeyTop || isDeck || isTrayFloor;

    // At a small size the finest edges are thinner than a pixel, and take more.
    constexpr float2 offsets[] = {
        float2(-0.4375, 0.0625), float2(0.0625, -0.4375), float2(0.4375, -0.0625), float2(-0.0625, 0.4375),
        float2(-0.1875, -0.3125), float2(0.3125, -0.1875), float2(0.1875, 0.3125), float2(-0.3125, 0.1875),
    };
    int sampleCount = isSmooth ? 1 : uniforms.pixelsPerMillimeter < 8.0 ? 8 : 4;
    Look sum = {};
    for (int i = 0; i < sampleCount; i++) {
        float2 offset = isSmooth ? 0.0 : offsets[i] / uniforms.pixelsPerMillimeter;
        float3 direction = normalize(toSurface + float3(offset, 0.0));
        float start = isKeyTop ? keyTop - key.travel : isDeck ? 0.0 : keyTop + 0.02;
        float3 point = uniforms.eye + direction * ((start - uniforms.eye.z) / direction.z);

        if (!isKeyTop && !isDeck) {
            for (int step = 0; step < 40 && point.z > -blockThickness; step++) {
                if (toOutline > -blockEdge && point.z < -blockEdge) {
                    point = onSide(point, direction);
                    break;
                }
                float distance = sceneDistance(point, key);
                if (distance < 0.0015) {
                    break;
                }
                point += direction * distance;
            }
        }
        if (point.z <= -blockThickness + 1e-3) {
            continue;
        }
        float toKey = keyDistance(point, key);
        float toCase = caseDistance(point, key);
        float toBottom = wellDistance(point, key);
        // A ray that skims the side of a well may not get to the bottom, but there is nothing else for it to meet.
        if (toTray < 0.0 && point.z < trayFloor - 0.1) {
            toBottom = min(toBottom, 0.05);
        }
        Look look;
        if (toBottom < min(toKey, toCase)) {
            // The walls of the well glow a little, as light gets into them from above.
            look = inside(point, direction.xy / -direction.z, 0.0, board, legends, keys, uniforms);
            look.room = 0.75 * look.room + 0.03 * uniforms.dye;
            look.lamps *= 0.75;
        } else if (toKey < toCase && index == DisplayKey) {
            look = shadeDisplay(point, -direction, key, dots, uniforms);
        } else if (toKey < toCase) {
            look = shadeKey(point, -direction, index, keys, legends, board, uniforms);
        } else {
            look = shadeCase(point, -direction, key, keys, shadow, legends, board, uniforms);
        }
        sum.room += look.room;
        sum.lamps += look.lamps;
        sum.spill += look.spill;
        sum.coverage += 1.0;
    }
    return { sum.room / sampleCount, sum.lamps / sampleCount, sum.spill / sampleCount, sum.coverage / sampleCount };
}

struct RestingLook {
    float4 room [[color(0)]];
    float4 lamps [[color(1)]];
};

/// Draws the whole block with its keys up. As long as nothing but keys move, that only has to be done once.
fragment RestingLook restingFragment(BlockVertexOut in [[stage_in]],
                                     constant BlockUniforms &uniforms [[buffer(BufferIndexUniforms)]],
                                     constant KeyState *keys [[buffer(BufferIndexKeys)]],
                                     constant uint *dots [[buffer(BufferIndexDots)]],
                                     texture2d_array<float> legends [[texture(TextureIndexLegends)]],
                                     texture2d<float> shadow [[texture(TextureIndexShadow)]],
                                     texture2d_array<float> board [[texture(TextureIndexBoard)]])
{
    float2 desk = onDesk(in.point, uniforms);
    if (min(blockOutline(in.point), blockOutline(desk)) > 0.5) {
        return {};
    }
    Look look = lookAt(in.point, uniforms, keys, dots, legends, shadow, board);
    return { float4(look.room, look.coverage), float4(look.lamps, look.spill) };
}

/// Puts the light of the lamps on what was drawn before, and draws the keys that are not as they were.
fragment float4 blockFragment(BlockVertexOut in [[stage_in]],
                              constant BlockUniforms &uniforms [[buffer(BufferIndexUniforms)]],
                              constant KeyState *keys [[buffer(BufferIndexKeys)]],
                              constant uint *dots [[buffer(BufferIndexDots)]],
                              texture2d_array<float> legends [[texture(TextureIndexLegends)]],
                              texture2d<float> shadow [[texture(TextureIndexShadow)]],
                              texture2d_array<float> board [[texture(TextureIndexBoard)]],
                              texture2d<float> restingRoom [[texture(TextureIndexRestingRoom)]],
                              texture2d<float> restingLamps [[texture(TextureIndexRestingLamps)]])
{
    uint2 pixel = uint2(in.position.xy);
    KeyState key = keys[nearestKey(in.point, keys)];
    Look look;
    if (key.isMoving && keyOutline(in.point, key) < wellGap + 0.7) {
        look = lookAt(in.point, uniforms, keys, dots, legends, shadow, board);
    } else {
        float4 room = restingRoom.read(pixel);
        float4 lamps = restingLamps.read(pixel);
        look = { room.rgb, lamps.rgb, lamps.a, room.a };
    }

    float shade = look.coverage < 1.0 ? shadeOpacity(in.point, pixel, shadow, uniforms) : 0.0;
    if (look.coverage == 0.0) {
        return float4(0.0, 0.0, 0.0, shade);
    }
    float3 color = look.room + look.lamps * lampLight(in.point, keys)
                 + pow(uniforms.dye, 0.6) * look.spill * spill(in.point, keys) + glare(in.point, keys, uniforms) * look.coverage;
    return float4(encoded(color / look.coverage) * look.coverage, mix(shade, 1.0, look.coverage));
}
