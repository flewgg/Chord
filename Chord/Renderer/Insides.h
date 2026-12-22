#ifndef Insides_h
#define Insides_h

#include "Backlight.h"
#include "Light.h"
#include "Plastic.h"
#include "Shape.h"
#include "Soft.h"

/// The tops of the parts on the circuit board, and the board itself.
constant float partsTop = -2.4;
constant float boardTop = -3.2;
/// How far the light of the main lamp moves to the side for every millimetre it falls.
constant float2 lampSlant = float2(0.307, -0.279);

static float toLettering(float2 point, KeyState key, uint index, texture2d_array<float> legends)
{
    constexpr sampler smooth(filter::linear, address::clamp_to_edge);
    // Moulded letters are bolder than the ones a laser cuts into paint.
    constexpr float bolder = 0.055;
    float2 span = float2(legends.get_width(), legends.get_height()) / LegendTexelsPerMillimeter;
    return legends.sample(smooth, (point - key.center - key.offset + key.halfSize) / span, index).r - bolder;
}

/// What light keeps of its colour on one way through a key.
static float3 throughKey(constant BlockUniforms &uniforms)
{
    return pow(uniforms.dye, keyWall / dyeDepth);
}

/// What the light of the room has kept of its colour when it gets to the board: it came through a key, or through the
/// white plastic around it, which lets less through the milkier it is. Letters and the display let nothing through, and
/// edges send it elsewhere.
static float3 roomThrough(float2 point, texture2d_array<float> legends, constant KeyState *keys,
                          constant BlockUniforms &uniforms)
{
    constexpr float penumbra = 0.24;
    uint index = nearestKey(point, keys);
    float toKey = keyOutline(point, keys[index]);
    float isKey = within(toKey, penumbra);
    float3 dye = throughKey(uniforms);
    float3 kept = mix(white / (1.0 + 0.34 / uniforms.scatterDepth), dye, isKey);
    kept *= 1.0 - isKey * (index == DisplayKey ? 1.0 : 0.80 * within(toLettering(point, keys[index], index, legends), penumbra));
    return kept * (1.0 - 0.40 * within(abs(toKey) - 0.12, penumbra));
}

/// The board, or the parts that stand on it, with the key above them as far down as it is. Premultiplied.
static float4 onBoard(float2 point, uint slice, float blur, float travel, texture2d_array<float> board,
                      constant BlockUniforms &uniforms)
{
    constexpr sampler smooth(filter::linear, mip_filter::linear, address::clamp_to_edge);
    float2 position = 0.5 + point / float2(BlockWidth, -BlockHeight);
    float detail = log2(BoardTexelsPerMillimeter * max(blur, 1.0 / uniforms.pixelsPerMillimeter));
    float4 up = board.sample(smooth, position, slice, level(detail));
    return travel > 0.0 ? mix(up, board.sample(smooth, position, slice + BoardSliceKeysDown, level(detail)), travel) : up;
}

/// What is seen of the inside of the case from a point on its surface, along a ray that moves to the side by `slant`.
/// Cloudy plastic blurs it, what is deeper down more than what is right behind it.
static Look inside(float3 point, float2 slant, float blur, texture2d_array<float> board, texture2d_array<float> legends,
                     constant KeyState *keys, constant BlockUniforms &uniforms)
{
    float2 onParts = point.xy + slant * (point.z - partsTop);
    float2 behind = point.xy + slant * (point.z - boardTop);
    KeyState key = keys[nearestKey(point.xy, keys)];
    float4 parts = onBoard(onParts, 1, blur, key.travel, board, uniforms);
    float4 bare = onBoard(behind, 0, blur * 1.6, key.travel, board, uniforms);

    // Two thirds of the light come from the lamp, the rest from everywhere.
    // White walls hand it on to each other, which is worth another two thirds.
    float3 room = 1.7 * diffuseLight(float3(behind, 0.0), float3(0.0, 0.0, 1.0));
    float3 above = roomThrough(behind, legends, keys, uniforms);
    float3 onBare = room * mix(above, roomThrough(behind + lampSlant * boardTop, legends, keys, uniforms), 0.65);
    float3 onTops = room * mix(above, roomThrough(onParts + lampSlant * partsTop, legends, keys, uniforms), 0.65);
    // Light that gets out from under a key has been through its plastic.
    float3 lamps = mix(pow(uniforms.dye, 0.5), 1.0, within(keyOutline(behind, keys[nearestKey(behind, keys)]), 0.5));

    // Where there is no board, the bottom of the case shows.
    float3 far = (1.0 - parts.a) * (bare.rgb + (1.0 - bare.a) * 0.30);
    // The lamps are on the board, so what stands on it is dark against their light.
    return { parts.rgb * onTops + far * onBare, lamps * (0.12 * parts.rgb + 1.75 * far + lampsSeen(onParts, key)), 0.0, 1.0 };
}

#endif
