#ifndef Light_h
#define Light_h

#include <metal_stdlib>

using namespace metal;

/// A softbox: a spherical Gaussian aimed at the block from a fixed place in the room, close enough that
/// its reflection slides across the plastic.
struct Softbox {
    float3 position;
    float sharpness;
    float3 radiance;
};

/// All of it comes from above, which is what makes the tray read as sunk in rather than standing out. The lamps are warm
/// and the daylight is cool.
constant Softbox softboxes[] = {
    // A lamp overhead, off to the left: the sheen that falls off across the block.
    { float3(-66.0, 60.0, 215.0), 15.0, float3(1.67, 1.60, 1.49) },
    // Daylight from the right.
    { float3(150.0, -30.0, 210.0), 9.0, float3(0.34, 0.37, 0.43) },
    // The wall behind the screen: fills the lower wall of the tray and the upper edges of the keys.
    { float3(-30.0, 190.0, 210.0), 7.0, float3(0.61, 0.63, 0.67) },
    // A window far off to the left. It carries the light on the right wall of the tray on up to the top.
    { float3(-310.0, 20.0, 148.0), 8.0, float3(0.45, 0.48, 0.53) },
    // A strip low in front, for the thin line along the lower edges.
    { float3(10.0, -300.0, 4.0), 34.0, float3(3.00, 3.04, 3.16) },
};
constant float3 roomLight = float3(0.100, 0.104, 0.112);

/// The room as seen from a point, looking one way.
static inline float3 roomRadiance(float3 point, float3 direction)
{
    float3 light = roomLight;
    for (Softbox box : softboxes) {
        light += box.radiance * exp(box.sharpness * (dot(direction, normalize(box.position - point)) - 1.0));
    }
    return light;
}

/// How much of a lobe lies beyond a straight edge that is `angle` past its axis.
static inline float beyond(float angle, float sharpness)
{
    float x = angle * sqrt(sharpness * 0.5);
    return 0.5 - 0.5 * sign(x) * sqrt(1.0 - exp(-1.2732 * x * x));
}

static inline float angleAboveDesk(float3 direction)
{
    return asin(clamp(direction.z, -1.0, 1.0));
}

/// Something that stands up beside a point, straight and long enough to hide all of the room below its
/// upper edge.
struct Blind {
    float2 toward;
    /// From straight up to its upper edge.
    float angle;

    Blind(float2 toward, float distance, float height)
        : toward(toward), angle(atan2(max(distance, 0.0), height)) {}

    float hides(float3 axis, float sharpness) const
    {
        float2 across = float2(dot(axis.xy, toward), axis.z);
        return beyond(angle - atan2(across.x, across.y), sharpness * dot(across, across));
    }
};

/// What a lobe gathers from the room over the edges of the blinds around the point. The product of two
/// spherical Gaussians is a third, so soft light needs no samples and carries no noise.
template <size_t count>
static float3 gather(float3 point, float3 direction, float sharpness, thread const array<Blind, count> &blinds)
{
    float open = 1.0;
    for (size_t i = 0; i < count; i++) {
        open *= 1.0 - blinds[i].hides(direction, sharpness);
    }
    float3 light = roomLight * open;
    for (Softbox box : softboxes) {
        float3 axis = direction * sharpness + normalize(box.position - point) * box.sharpness;
        float both = length(axis);
        float open = 1.0;
        for (size_t i = 0; i < count; i++) {
            open *= 1.0 - blinds[i].hides(axis / both, both);
        }
        light += box.radiance * (sharpness / both * exp(both - sharpness - box.sharpness) * open);
    }
    return light;
}

static inline float3 gather(float3 point, float3 direction, float sharpness)
{
    float3 light = roomLight;
    for (Softbox box : softboxes) {
        float both = length(direction * sharpness + normalize(box.position - point) * box.sharpness);
        light += box.radiance * (sharpness / both * exp(both - sharpness - box.sharpness));
    }
    return light;
}

static inline float3 diffuseLight(float3 point, float3 normal)
{
    return gather(point, normal, 2.13) * 1.17;
}

/// What a polished surface mirrors of the lamp overhead: a long rectangle of cloth, brighter toward one end, with edges
/// as soft as the surface is rough. It lies on top of whatever is below, and stops where the surface does, which is what
/// makes something clear look like it is there.
static inline float3 mirroredLamp(float3 point, float3 mirrored, float roughness)
{
    constexpr float3 middle = float3(-62.0, 58.0, 215.0);
    constexpr float2 heading = float2(0.86, 0.51);
    constexpr float2 halfSize = float2(92.0, 40.0);
    float distance = (middle.z - point.z) / max(mirrored.z, 0.05);
    float2 away = point.xy + mirrored.xy * distance - middle.xy;
    away = float2(dot(away, heading), dot(away, float2(-heading.y, heading.x)));
    float2 inside = (halfSize - abs(away)) / (distance * roughness);
    float2 cover = 0.5 + 0.5 * inside / sqrt(1.0 + inside * inside);
    float above = saturate(mirrored.z * 5.0);
    return float3(6.4, 6.3, 6.1) * (above * cover.x * cover.y * mix(1.0, 0.45, saturate(0.5 + 0.5 * away.x / halfSize.x)));
}

#endif
