#ifndef ShaderTypes_h
#define ShaderTypes_h

#include <simd/simd.h>

#define KeyCount 4
/// The one that is a display, of so many dots each way, so far apart. A row of them takes four words of 32.
#define DisplayKey 3
#define DisplayRows 25
#define DisplayColumns 111
#define DisplayRowLength 4
#define DisplayPitch 0.5f
#define LegendTexelsPerMillimeter 20.0f
#define ShadowTexelsPerMillimeter 2.0f
#define BoardTexelsPerMillimeter 20.0f
/// The board and the parts on it with all keys up are slices 0 and 1. With all of them down they follow after these.
#define BoardSliceKeysDown 2
#define BlockWidth 88.0f
#define BlockHeight 63.4f

typedef enum BufferIndex {
    BufferIndexUniforms = 0,
    BufferIndexKeys = 1,
    BufferIndexSegments = 2,
    BufferIndexShapes = 3,
    BufferIndexDots = 4,
} BufferIndex;

typedef enum TextureIndex {
    TextureIndexLegends = 0,
    TextureIndexShadow = 1,
    TextureIndexBoard = 2,
    TextureIndexRestingRoom = 3,
    TextureIndexRestingLamps = 4,
} TextureIndex;

/// Lengths are millimetres, measured from the middle of the block: x right, y up, z out of the screen.
/// The top of the block is z = 0, and is shown at its true size.
typedef struct {
    simd_float3 eye;
    /// What is left of white light after one pass through the plastic.
    simd_float3 dye;
    simd_float3 lettering;
    simd_float2 windowSize;
    float pixelsPerMillimeter;
    /// How much of the case's plastic it takes to scatter most of the light.
    float scatterDepth;
    float displayBrightness;
} BlockUniforms;

typedef struct {
    simd_float2 center;
    simd_float2 halfSize;
    /// No key sits quite in the middle of its hole, nor quite level.
    simd_float2 offset;
    simd_float2 tilt;
    float travel;
    /// How bright the lamps under it are.
    float glow;
    /// Whether it is anything but up and dark.
    uint32_t isMoving;
} KeyState;

typedef struct {
    uint32_t slice;
    uint32_t segmentCount;
} LegendUniforms;

/// Everything on the circuit board is made of rounded boxes.
typedef struct {
    simd_float2 center;
    simd_float2 halfSize;
    /// Along its width.
    simd_float2 heading;
    float corner;
    /// Of the superellipse that the corner is cut to.
    float exponent;
    float blur;
    uint32_t slice;
    /// How far its rim leans outward: toward the lamp it is brighter, and away from it darker.
    float lean;
    simd_float4 color;
} BoardShape;

#endif
