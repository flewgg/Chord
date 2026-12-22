#ifndef Plastic_h
#define Plastic_h

#include <metal_stdlib>

using namespace metal;

/// Polycarbonate, and how tightly its satin surface reflects.
constant float plasticIndex = 1.586;
constant float plasticReflectance = 0.051;
constant float plasticSharpness = 45.0;

/// How much plastic it takes to colour light as deeply as the dye can, and how much of a key's it takes to scatter most
/// of it.
constant float dyeDepth = 1.45;
constant float keyScatterDepth = 1.9;
/// How thick the top of a key is.
constant float keyWall = 1.05;

/// The plastic of the case.
constant float3 white = float3(0.900, 0.902, 0.895);

/// What a point looks like, in the light of the room and in that of the lamps on the board, each at its full strength.
/// Light adds up, so either can change without anything having to be worked out again.
struct Look {
    float3 room;
    float3 lamps;
    /// How much it catches of the light that gets out around a key.
    float spill;
    float coverage;
};

/// Clear plastic with a little milk and some dye in it. That is all there is to the white case and to the keys: they only
/// differ in how thick they are, how milky, and what colour. Light from below is dyed on its way through, and lost to the
/// milk bit by bit. What the milk catches comes from above, or from the lamps through the plastic itself.
static inline Look plastic(Look behind, float depth, float scatterDepth, float3 dye, float3 room, float3 lamps)
{
    float3 through = pow(dye, depth / dyeDepth) * exp(-depth / scatterDepth);
    float3 caught = dye * (1.0 - exp(-depth / scatterDepth));
    return { through * behind.room + caught * room, through * behind.lamps + caught * lamps, 0.0, 1.0 };
}

/// The milk also blurs what is behind it.
static inline float plasticBlur(float depth, float scatterDepth)
{
    return 0.14 * depth / sqrt(scatterDepth);
}

/// How far to the side a ray moves for every millimetre it falls, once a slope has bent it.
static inline float2 plasticSlant(float3 view, float3 normal)
{
    float3 heading = refract(-view, normal, 1.0 / plasticIndex);
    return heading.xy / max(-heading.z, 0.4);
}

#endif
