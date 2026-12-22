#ifndef Shape_h
#define Shape_h

#include <metal_stdlib>
#include "ShaderTypes.h"

using namespace metal;

// The body, in millimetres: as thick as a closed 13-inch MacBook Air, with the corners of its outline. The top rolls over
// the edge like a pebble.
constant float2 blockHalfSize = float2(BlockWidth, BlockHeight) * 0.5;
constant float blockThickness = 11.3;
constant float blockCorner = 12.7;
constant float blockCornerExponent = 2.45;
constant float blockEdge = 5.6;
constant float blockEdgeExponent = 2.6;

// Its keyboard.
constant float keyTop = 0.10;
constant float keyBottom = -1.36;
constant float keyEdgeRadius = 0.38;
constant float keyDraft = 0.03;
constant float keyCorner = 2.87;
/// How much narrower a pressed key looks on each side.
constant float pressedInset = 0.08;
constant float wellGap = 0.40;
constant float wellCorner = 2.90;
constant float wellCornerExponent = 3.0;
constant float wellEdgeRadius = 0.32;
constant float wellFloor = -2.575;
constant float trayFloor = -0.93;
constant float2 trayHalfSize = float2(32.825, 20.51);
constant float trayCorner = 5.8;
/// How wide the step down into the tray is.
constant float trayStep = 1.9;

/// Distance to a corner cut to a superellipse: Apple's continuous corner, with no seam where the curve
/// meets the straight sides. `point` is measured from where the curve would have its centre.
static inline float continuousCorner(float2 point, float extent, float exponent)
{
    if (point.x <= 0.0 || point.y <= 0.0) {
        return max(point.x, point.y) - extent;
    }
    float2 unit = point / extent;
    float2 power = pow(unit, exponent - 1.0);
    float sum = dot(power, unit);
    float norm = pow(sum, 1.0 / exponent);
    float slope = length(power) * norm / sum;
    return (norm - 1.0) * extent / slope;
}

static inline float continuousRectangle(float2 point, float2 halfSize, float extent, float exponent)
{
    return continuousCorner(abs(point) - halfSize + extent, extent, exponent);
}

static inline float blockOutline(float2 point)
{
    return continuousRectangle(point, blockHalfSize, blockCorner, blockCornerExponent);
}

static inline float2 outlineNormal(float2 point)
{
    constexpr float2 step = float2(0.02, 0.0);
    return normalize(float2(blockOutline(point + step.xy) - blockOutline(point - step.xy),
                            blockOutline(point + step.yx) - blockOutline(point - step.yx)));
}

static inline float trayOutline(float2 point)
{
    return continuousRectangle(point, trayHalfSize, trayCorner, 2.5);
}

static inline float keyOutline(float2 point, KeyState key)
{
    return continuousRectangle(point - key.center - key.offset, key.halfSize, keyCorner, 4.0);
}

/// The cutout around a key, a little rounder than the key itself.
static inline float wellOutline(float2 point, KeyState key)
{
    return continuousRectangle(point - key.center, key.halfSize + wellGap, wellCorner, wellCornerExponent);
}

static inline float2 towardKey(float2 point, KeyState key)
{
    float2 offset = key.center + key.offset - point;
    float2 beyondCorner = max(abs(offset) - key.halfSize + keyCorner, 0.0);
    return normalize(sign(offset) * beyondCorner + 1e-6);
}

static inline float keyDistance(float3 point, KeyState key)
{
    float top = keyTop - key.travel;
    float bottom = keyBottom - key.travel;
    float side = keyOutline(point.xy, key) + pressedInset * key.travel + keyDraft * saturate((point.z - bottom) / (top - bottom));
    float middle = (top + bottom) * 0.5;
    float2 edge = float2(side, fabs(point.z - middle) - (top - bottom) * 0.5) + keyEdgeRadius;
    return min(max(edge.x, edge.y), 0.0) + length(max(edge, 0.0)) - keyEdgeRadius;
}

/// The block, with a tray sunk into it.
static inline float mouldedSurface(float3 point)
{
    float inward = -trayOutline(point.xy);
    if (inward <= 0.0) {
        return continuousCorner(float2(blockOutline(point.xy), point.z) + blockEdge, blockEdge, blockEdgeExponent);
    }
    return 0.9 * (point.z - trayFloor * smoothstep(0.0, trayStep, inward));
}

static inline float caseDistance(float3 point, KeyState key)
{
    float hole = -wellOutline(point.xy, key);
    float2 edge = float2(mouldedSurface(point), hole) + wellEdgeRadius;
    return min(max(edge.x, edge.y), 0.0) + length(max(edge, 0.0)) - wellEdgeRadius;
}

/// The bottom of the well that the key sits in.
static inline float wellDistance(float3 point, KeyState key)
{
    return max(point.z - wellFloor, wellOutline(point.xy, key) - 0.2);
}

static inline float sceneDistance(float3 point, KeyState key)
{
    return min(min(keyDistance(point, key), caseDistance(point, key)), wellDistance(point, key));
}

/// The keys are further apart than a ray drifts on its way down, so each ray can only meet one.
static inline uint nearestKey(float2 point, constant KeyState *keys)
{
    uint nearest = 0;
    float best = INFINITY;
    for (uint i = 0; i < KeyCount; i++) {
        float2 outside = abs(point - keys[i].center) - keys[i].halfSize;
        float distance = max(outside.x, outside.y);
        if (distance < best) {
            best = distance;
            nearest = i;
        }
    }
    return nearest;
}

struct KeySurface {
    KeyState key;
    float operator()(float3 point) const thread { return keyDistance(point, key); }
};

struct CaseSurface {
    KeyState key;
    float operator()(float3 point) const thread { return caseDistance(point, key); }
};

template <typename Surface>
static float3 surfaceNormal(float3 point, Surface surface)
{
    constexpr float2 step = float2(1.0, -1.0) * 0.004;
    return normalize(step.xyy * surface(point + step.xyy) + step.yyx * surface(point + step.yyx)
                     + step.yxy * surface(point + step.yxy) + step.xxx * surface(point + step.xxx));
}

#endif
