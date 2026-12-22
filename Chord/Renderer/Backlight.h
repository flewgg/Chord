#ifndef Backlight_h
#define Backlight_h

#include "Light.h"
#include "Shape.h"

/// The LEDs stand in two rows under every key, one above its switch and one below, all the same distance apart. The display
/// needs none.
constant float lampSpacing = 10.0;
constant float lampRow = 7.3;

/// From a point to the nearest LED of a key, seen from the middle of the key.
static float2 awayFromLamp(float2 offset, KeyState key)
{
    float last = (round(key.halfSize.x / lampSpacing) - 0.5) * lampSpacing;
    float nearest = (floor(offset.x / lampSpacing) + 0.5) * lampSpacing;
    return offset - float2(clamp(nearest, -last, last), copysign(lampRow, offset.y));
}

constant float3 lampColor = float3(0.95, 0.99, 1.06);

/// How bright the lamps under a key are, bright enough to stand out in daylight. They are off until it is pressed.
static float keyLevel(KeyState key)
{
    return 1.84 * key.glow;
}

/// The light of all lamps on a point of the board. Under their own key it is even but for a pool around every lamp, and
/// it dies away through the rest of the case.
static inline float3 lampLight(float2 point, constant KeyState *keys)
{
    float light = 0.0;
    for (uint i = 0; i < KeyCount; i++) {
        float2 away = awayFromLamp(point - keys[i].center, keys[i]);
        float further = 1.0 + max(keyOutline(point, keys[i]), 0.0) / 5.0;
        float pool = 0.62 + 0.55 / (1.0 + dot(away, away) / 7.0);
        light += keyLevel(keys[i]) * pool / (further * further);
    }
    return lampColor * light;
}

/// The lamps themselves, next to the light they give.
static float lampsSeen(float2 point, KeyState key)
{
    float2 away = awayFromLamp(point - key.center, key);
    return key.glow > 0.0 ? 4.3 * exp(-dot(away, away) / 0.45) : 0.0;
}

/// The light that gets out around a key that is down, onto what is right next to it.
static inline float3 spill(float2 point, constant KeyState *keys)
{
    float light = 0.0;
    for (uint i = 0; i < KeyCount; i++) {
        light += keyLevel(keys[i]) * exp(-max(keyOutline(point, keys[i]) - wellGap, 0.0) / 0.9);
    }
    return lampColor * light;
}

/// The glare of lit keys over what is next to them. It is scattered in the lens of an eye or a camera, and dies away
/// with the square of the distance.
static inline float3 glare(float2 point, constant KeyState *keys, constant BlockUniforms &uniforms)
{
    float light = 0.0;
    for (uint i = 0; i < KeyCount; i++) {
        float further = 1.0 + max(keyOutline(point, keys[i]), 0.0) / 2.2;
        light += keys[i].glow * 0.14 / (further * further);
    }
    float toDisplay = keyOutline(point, keys[DisplayKey]);
    float further = 1.0 + max(toDisplay, 0.0) / 2.2;
    float outside = smoothstep(-0.4, 0.2, toDisplay);
    return uniforms.dye * light + uniforms.lettering * (0.10 * outside * uniforms.displayBrightness / (further * further));
}

#endif
