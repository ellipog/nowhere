#version 330
#extension GL_ARB_separate_shader_objects : require

// Places the faces of the world's blocks, and tells terrain.fsh where in the Backrooms each of them is.
//
// The game keeps faces in one long buffer of whole numbers, four to a texel. A face is two texels: where its block is, its
// colour, how lit its corners are, and which shape it has. A shape is four corners of a place and a spot in the atlas.

#include <minecraft:globals.glsl>
#include <minecraft:projection.glsl>
#include <minecraft:terrainglobals.glsl>
#include <minecraft:fog.glsl>
#include <minecraft:sample_lightmap.glsl>
#include <backrooms:pieces.glsl>
#include <backrooms:cables.glsl>
#include <backrooms:sparks.glsl>

#ifdef MULTIDRAW_TERRAIN
layout(location = 0) in ivec3 ChunkPosition;
layout(location = 1) in float ChunkVisibility;
layout(location = 2) in ivec2 BufferStartOffsets;
#else
#include <minecraft:chunksection.glsl>
#endif

uniform usamplerBuffer TerrainVertexBuffer;
#ifndef OIT_ALPHA_ONLY
uniform sampler2D Sampler2;
#endif

layout(location = 0) out vec4 tint;
layout(location = 1) out vec2 uv;
layout(location = 2) out vec2 away;
layout(location = 3) out float shown;
layout(location = 4) out vec3 level_place;
layout(location = 5) out vec3 camera_place;
layout(location = 6) flat out ivec2 level_base;
layout(location = 7) out float level_lit;
layout(location = 8) out vec2 level_area;
// How far the lamps are out, and how much of where the camera is has dead ones
layout(location = 9) flat out vec2 level_dark;
layout(location = 10) flat out int level_sets;
// The way to a cable that sparks, as long as it's bright
layout(location = 11) out vec3 level_flash;

// Stains and such repeat after this many blocks, a whole number of pieces and of sections. The carpet is at GROUND.
const int REPEAT = 240;
const int GROUND = 64;

int byte_of(uint word, int n) {
    return int((word >> uint(8 * n)) & 255u);
}

// How much light a corner of the furniture gets, which is hidden in its place in the texture. Between a quarter and three of
// a pixel there's one bit for which end of the picture it is, and six for the two corners at that end: those across have the
// first three bits of each one's light, and those down the last three. See backrooms/tools/parts.calx.
float hidden_light(vec2 pixel) {
    ivec2 bits = ivec2((fract(pixel) - 0.25) * 256.0 + 0.5);
    ivec2 end = bits >> 6;
    float much = float(((bits.x >> (3 * end.y)) & 7) * 8 + ((bits.y >> (3 * end.x)) & 7)) / 63.0;
    return much * much;
}

void main() {
    int corner = gl_VertexIndex & 3;
    int at = BufferStartOffsets.x + (gl_VertexIndex >> 2) * PER_FACE_INCREMENT;
    uvec4 face = texelFetch(TerrainVertexBuffer, at);
    uvec4 more = texelFetch(TerrainVertexBuffer, at + 1);

    int shape = BufferStartOffsets.y + int(more.y) * PER_BAKED_FACE_INCREMENT + corner * PER_BAKED_FACE_VERTEX_INCREMENT;
    vec4 point = uintBitsToFloat(texelFetch(TerrainVertexBuffer, shape));
    uv = vec2(point.w, uintBitsToFloat(texelFetch(TerrainVertexBuffer, shape + 1).x));

    // Fifteenths of a block, and up to 7 of them below nothing, for plants that stand a little off
    vec3 place = point.xyz + (vec3(byte_of(face.x, 0), byte_of(face.x, 1), byte_of(face.x, 2)) - 7.0) / 15.0;
    ivec3 block = ChunkPosition + ivec3(byte_of(face.x, 0), byte_of(face.x, 1), byte_of(face.x, 2)) / 15;
    vec2 pixel = uv * vec2(TextureSize);
    bool sways = all(lessThan(abs(fract(pixel) - 0.125), vec2(0.02)));
    if (sways) {
        // a cable from the ceiling, which sways a little
        float hangs = max(float(GROUND + 3 - ChunkPosition.y) - place.y, 0.0);
        float one = float(pick(block.xz, 83u) & 255u) * 0.0245;
        float time = GameTime * 1200.0;
        place.xz += hangs * (0.6 + 0.4 * hangs) * (0.026 * sin(time * 1.31 + one) * vec2(sin(one * 3.0), cos(one * 3.0)) + 0.012 * sin(time * vec2(2.17, 1.93) + one * 5.0));
    }
    vec3 eye = place + vec3(ChunkPosition - CameraBlockPos) + CameraOffset;
    gl_Position = ProjMat * ModelViewMat * vec4(eye, 1.0);

    float shade = float(byte_of(face.z, corner)) / 255.0;
    tint = vec4(vec3(byte_of(face.y, 1), byte_of(face.y, 2), byte_of(face.y, 3)) / 255.0 * shade, 1.0);
#ifndef OIT_ALPHA_ONLY
    uint lit = (corner < 2 ? face.w : more.x) >> uint(16 * (corner & 1));
    tint *= sample_lightmap(Sampler2, vec2(byte_of(lit, 0), byte_of(lit, 1)) / 255.0);
#endif

    away = vec2(fog_spherical_distance(eye), fog_cylindrical_distance(eye));
    // Sections fade in when they load, but never right by the camera
    shown = mix(1.0, ChunkVisibility, clamp(length(eye) / 16.0 - 1.0, 0.0, 1.0));

    // Whole numbers first, or places far out would be too coarse. They divide towards 0, so they're moved above it
    level_base = ((ChunkPosition.xz + REPEAT * 200000) / REPEAT - 200000) * REPEAT;
    level_place = place + vec3(ChunkPosition - ivec3(level_base.x, GROUND, level_base.y));
    camera_place = eye;
    level_lit = sways ? 0.5 : hidden_light(pixel);
    level_area = area_at(block.xz, place.xz + vec2(ChunkPosition.xz - block.xz));
    level_sets = sets_around(block.xz);
    level_flash = sparks_at(block.xz, place - vec3(block.x - ChunkPosition.x, GROUND - ChunkPosition.y, block.z - ChunkPosition.z), GameTime * 1200.0);
#ifdef OIT_ALPHA_ONLY
    level_dark = vec2(0.0);
#else
    // which lightmap.fsh left there
    level_dark = texelFetch(Sampler2, ivec2(0, 8), 0).rg;
#endif
}
