#ifndef Case_h
#define Case_h

#include "Backlight.h"
#include "Desk.h"
#include "Insides.h"
#include "Light.h"
#include "Noise.h"
#include "Shape.h"

/// The satin of the plastic.
constant Grain satin[] = {
    { 7.1, 0.030, float2(0.780, -0.626) },
    { 16.0, 0.060, float2(-0.292, 0.956) },
    { 33.0, 0.070, float2(0.921, 0.390) },
};

/// The inside of the plastic is flat, so it is thinnest under the tray, and its walls are solid.
constant float plasticBottom = -1.45;
constant float plasticWall = 2.6;

/// How much plastic there is to look through at a point of its surface. The walls of the wells go down past its bottom,
/// where a ray only cuts off a corner.
static float plasticDepth(float3 point)
{
    float inward = -blockOutline(point.xy);
    return max(point.z - plasticBottom, 0.4) + 6.0 * within(inward - plasticWall, 0.9);
}

static Blind keyBlind(float3 point, KeyState key, float distance)
{
    return Blind(towardKey(point.xy, key), distance, keyTop - key.travel - point.z);
}

/// The key on the other side of a rib hides the room just as the nearest one does.
static array<Blind, 2> keysBeside(float3 point, constant KeyState *keys)
{
    uint nearest[2] = { 0, 0 };
    float distances[2] = { INFINITY, INFINITY };
    for (uint i = 0; i < KeyCount; i++) {
        float distance = keyOutline(point.xy, keys[i]);
        if (distance < distances[0]) {
            distances[1] = distances[0];
            nearest[1] = nearest[0];
            distances[0] = distance;
            nearest[0] = i;
        } else if (distance < distances[1]) {
            distances[1] = distance;
            nearest[1] = i;
        }
    }
    array<Blind, 2> blinds = {
        keyBlind(point, keys[nearest[0]], distances[0]),
        keyBlind(point, keys[nearest[1]], distances[1]),
    };
    return blinds;
}

/// One piece of white plastic from edge to edge, as round as a pebble where it rolls over the side. How thick it is
/// decides what it looks like: milky at the walls, frosted over the board, and clear in the tray. The slopes in between
/// bend what is behind them, like the edges of a lens.
static Look shadeCase(float3 point, float3 view, KeyState key, constant KeyState *keys, texture2d<float> shadow,
                      texture2d_array<float> legends, texture2d_array<float> board, constant BlockUniforms &uniforms)
{
    bool isFlat = trayOutline(point.xy) >= 0.0 && blockOutline(point.xy) < -blockEdge;
    float3 smooth = isFlat ? float3(0.0, 0.0, 1.0) : surfaceNormal(point, CaseSurface { key });
    float bent = saturate((1.0 - smooth.z) * 2.5);
    float2 grain = grainSlope(satin, point.xy, uniforms.pixelsPerMillimeter) * (1.0 - bent);
    float3 normal = normalize(smooth - float3(grain, 0.0));
    float facing = max(dot(normal, view), 0.15);
    float3 mirrored = reflect(-view, normal);
    float fresnel = plasticReflectance + (1.0 - plasticReflectance) * pow(1.0 - facing, 5.0);
    float3 desk = bent > 0.0 ? deskRadiance(point, smooth, shadow, uniforms) : 0.0;

    // Light goes a little way into it before it comes back out, which takes the hardness out of its shading.
    float3 softened = normalize(smooth + float3(0.0, 0.0, 0.5));
    float3 diffuse = 1.58 * mix(gather(point, softened, 2.13, keysBeside(point, keys)) * 1.17, desk, 0.45 * saturate(1.0 - smooth.z));
    float depth = plasticDepth(point);
    Look behind = inside(point, plasticSlant(view, smooth), plasticBlur(depth, uniforms.scatterDepth), board, legends, keys,
                         uniforms);
    // A key that is down lights the plastic around it in its own colour.
    Look look = plastic(behind, depth, uniforms.scatterDepth, white, diffuse, 0.70 * pow(uniforms.dye, 0.6));
    look.spill = 0.9 * dot(white, 1.0 / 3.0) * (1.0 - exp(-depth / uniforms.scatterDepth));

    // Around the keys it is cut through, and the edge catches the light of the room on the far side.
    float away = 0.5 + 0.5 * dot(towardKey(point.xy, key), float2(0.55, -0.83));
    look.room += 0.16 * away * away * line(wellOutline(point.xy, key) - 0.14, 0.10);

    // Flat, it mirrors whoever looks at it from above. Where it rolls over, it mirrors the lamps, and then the desk.
    float sharpness = plasticSharpness / facing;
    float3 reflected = gather(point, mirrored, sharpness);
    reflected = max(reflected - 0.75 * roomLight * (1.0 - bent), 0.0) + 5.0 * bent * max(reflected - 1.2 * roomLight, 0.0);
    reflected = mix(reflected, desk, bent * beyond(angleAboveDesk(mirrored), sharpness));
    float3 lamp = mirroredLamp(point, reflect(-view, normalize(smooth - 0.15 * float3(grain, 0.0))), 0.11);
    look.room += (reflected * mix(0.28, 1.0, bent) + lamp) * min(fresnel, 0.35);
    return look;
}

#endif
