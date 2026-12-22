#ifndef Keycap_h
#define Keycap_h

#include "Backlight.h"
#include "Insides.h"
#include "Light.h"
#include "Noise.h"
#include "Shape.h"

constant float keyEdgeSharpness = 8.0;
constant float keyEdgeGloss = 5.0;

/// The fine tooth of the keycaps.
constant Grain teeth[] = {
    { 5.1, 0.018, float2(-0.530, 0.848) },
    { 9.7, 0.038, float2(0.883, -0.469) },
    { 24.0, 0.049, float2(0.602, 0.799) },
    { 47.0, 0.042, float2(-0.454, 0.891) },
};

/// How much of a cone around the direction reaches the room before it meets a key or a wall.
static float openness(float3 point, float3 direction, float spread, KeyState key)
{
    if (point.z > keyTop - 0.12) {
        return 1.0;
    }
    float open = 1.0;
    float travelled = 0.10;
    for (int i = 0; i < 6; i++) {
        float3 position = point + direction * travelled;
        if (position.z > keyTop + 0.02) {
            break;
        }
        float distance = min(keyDistance(position, key), caseDistance(position, key));
        open = min(open, 0.5 + 0.5 * distance / (spread * travelled));
        travelled *= 1.7;
    }
    open = saturate(open);
    return open * open * (3.0 - 2.0 * open);
}

/// What the surface of a key mirrors. `smooth` is its normal, `lean` how it is tilted or domed, and `grain` its finish.
static float3 mirroredByKey(float3 point, float3 view, float3 smooth, float2 lean, float2 grain, KeyState key)
{
    // The rounded edge catches the light along its whole width. The sides below it face the wall of the well and
    // stay dark.
    float edge = 1.0 - smoothstep(0.90, 0.999, smooth.z);
    float3 normal = normalize(smooth - float3(lean + grain, 0.0) * (1.0 - edge));
    float3 mirrored = reflect(-view, normal);
    float open = mix(0.04, 1.0, openness(point, normalize(mirrored + normal), 0.7, key)) * smoothstep(0.0, 0.35, normal.z);
    float facing = saturate(dot(normal, view));
    float fresnel = plasticReflectance + (1.0 - plasticReflectance) * pow(1.0 - facing, 5.0);
    float3 reflected = gather(point, mirrored, mix(plasticSharpness, keyEdgeSharpness, edge) / max(facing, 0.15));
    // Polished, the top mirrors whoever looks at it from straight above.
    reflected = mix(reflected, 0.60 * max(reflected - 0.55 * roomLight, 0.0), 1.0 - edge);
    // The edge flashes where it faces a lamp and stays dark where it does not.
    reflected += keyEdgeGloss * edge * max(reflected - roomLight, 0.0);
    reflected += 0.40 * (1.0 - edge) * mirroredLamp(point, reflect(-view, normalize(smooth - float3(lean, 0.0))), 0.025);
    return reflected * (fresnel * open);
}

static Look shadeKey(float3 point, float3 view, uint index, constant KeyState *keys, texture2d_array<float> legends,
                     texture2d_array<float> board, constant BlockUniforms &uniforms)
{
    KeyState key = keys[index];
    bool isTop = keyOutline(point.xy, key) < -keyEdgeRadius - keyDraft - pressedInset * key.travel;
    float3 smooth = isTop ? float3(0.0, 0.0, 1.0) : surfaceNormal(point, KeySurface { key });
    float2 grain = grainSlope(teeth, point.xy, uniforms.pixelsPerMillimeter);
    float3 diffuse = diffuseLight(point, normalize(smooth - float3(key.tilt + grain, 0.0)));

    // A key is a thin top on thicker sides, and rounded where they meet, on the inside too. That bends what is behind it,
    // like the edge of a lens.
    float3 dye = uniforms.dye;
    float toSide = max(-keyOutline(point.xy, key), 0.0);
    float rim = saturate(1.0 - toSide / 1.4);
    float3 lens = normalize(smooth + float3(-towardKey(point.xy, key) * (1.1 * rim * rim), 0.0));
    float depth = keyWall + 1.6 * rim * rim;
    // What touches the plastic shows through sharply, and a key that is down rests on its switch.
    float blur = plasticBlur(depth, keyScatterDepth) * (1.0 - 0.6 * key.travel);
    Look behind = inside(point, plasticSlant(view, lens), blur, board, legends, keys, uniforms);
    Look look = plastic(behind, depth, keyScatterDepth, dye, 0.80 * diffuse, 0.52);
    // Light that does not get out at the top is led along inside, and leaves at the edges, most of it on the side away
    // from the lamp.
    float away = 0.5 + 0.5 * dot(-towardKey(point.xy, key), float2(0.55, -0.83));
    float leaving = exp(-toSide / 0.45);
    float seam = 1.0 - 0.30 * line(toSide - 0.15, 0.14);
    look.room = (look.room + dye * (0.35 * away * away * leaving) * diffuse) * seam;
    look.lamps = (look.lamps + dye * (0.30 * leaving)) * seam;
    look.room += mirroredByKey(point, view, smooth, key.tilt, grain, key);

    if (isTop) {
        float distance = toLettering(point.xy, key, index, legends);
        // They block the light from below, and so the plastic at their foot is darker.
        float foot = exp(-max(distance, 0.0) / 0.35);
        look.room *= 1.0 - 0.35 * foot;
        look.lamps *= 1.0 - 0.80 * foot;
        float coverage = saturate(0.5 - distance * uniforms.pixelsPerMillimeter);
        if (coverage > 0.0) {
            // They stand a hair above the key, with rounded edges: bright toward the lamp, dark away from it.
            constexpr float2 step = float2(0.55, -0.83) * 0.05;
            float turned = (toLettering(point.xy - step, key, index, legends) - toLettering(point.xy + step, key, index, legends))
                         / 0.10 * smoothstep(-0.09, 0.0, distance);
            float3 lit = diffuse * (1.85 + turned * (turned > 0.0 ? 0.9 : 0.5));
            // The paler the pigment, the more light it lets through from below.
            float through = 1.25 * dot(uniforms.lettering, float3(0.2126, 0.7152, 0.0722));
            look.room = mix(look.room, uniforms.lettering * lit, coverage);
            look.lamps = mix(look.lamps, uniforms.lettering * through, coverage);
        }
    }
    return look;
}

#endif
