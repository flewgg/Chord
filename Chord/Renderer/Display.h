#ifndef Display_h
#define Display_h

#include "Keycap.h"
#include "Plastic.h"

/// The display lies under black glass as large as a key.
constant float displayDepth = 0.5;
constant float dotRadius = 0.2;

static bool isDot(int2 place)
{
    return all(place >= 0) && all(place < int2(DisplayColumns, DisplayRows));
}

static float isLit(int2 place, constant uint *dots)
{
    return isDot(place) ? (dots[place.y * DisplayRowLength + place.x / 32] >> (place.x % 32)) & 1 : 0;
}

static Look shadeDisplay(float3 point, float3 view, KeyState key, constant uint *dots, constant BlockUniforms &uniforms)
{
    float3 smooth = surfaceNormal(point, KeySurface { key });
    float2 fromMiddle = point.xy - key.center - key.offset;
    float2 under = fromMiddle + displayDepth * plasticSlant(view, smooth);
    float2 place = under * float2(1.0, -1.0) / DisplayPitch + 0.5 * float2(DisplayColumns, DisplayRows);
    int2 nearest = int2(floor(place));

    // What a dot gives off is scattered in the glass, so its light also shows around it.
    float scattered = 0.0;
    for (int y = -2; y <= 2; y++) {
        for (int x = -2; x <= 2; x++) {
            int2 dot = nearest + int2(x, y);
            scattered += isLit(dot, dots) * exp(-DisplayPitch * distance(place, float2(dot) + 0.5) / 0.30);
        }
    }
    float toDot = DisplayPitch * distance(place, float2(nearest) + 0.5) - dotRadius;
    float cover = isDot(nearest) ? saturate(0.5 - toDot * uniforms.pixelsPerMillimeter) : 0.0;

    // Dots that are off are a little paler than what they are printed on.
    Look look = {};
    look.coverage = 1.0;
    look.room = diffuseLight(point, smooth) * (0.003 + 0.018 * cover);
    look.room += uniforms.lettering * uniforms.displayBrightness * (1.8 * isLit(nearest, dots) * cover + 0.09 * scattered);
    // The glass is domed, so it mirrors a little more of the room than a flat key does.
    float2 across = fromMiddle / key.halfSize;
    look.room += mirroredByKey(point, view, smooth, -0.17 * across, 0.0, key);
    return look;
}

#endif
