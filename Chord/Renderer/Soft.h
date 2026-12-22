#ifndef Soft_h
#define Soft_h

#include <metal_stdlib>

using namespace metal;

/// How much of a blurred shape covers a point, from the distance to its outline.
static inline float within(float distance, float blur)
{
    float inside = saturate(0.5 - distance / (2.6 * blur));
    return inside * inside * (3.0 - 2.0 * inside);
}

/// A soft line, seen across.
static inline float line(float distance, float width)
{
    return exp(-distance * distance / (width * width));
}

#endif
