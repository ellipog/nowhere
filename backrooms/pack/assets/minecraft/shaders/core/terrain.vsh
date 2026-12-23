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

// The level repeats after this many blocks, and its carpet is at this height.
const int REPEAT = 60;
const int GROUND = 64;

int byte_of(uint word, int n) {
    return int((word >> uint(8 * n)) & 255u);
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

    // Whole numbers first, or places far out would be too coarse
    ivec2 copy = ivec2(floor(vec2(ChunkPosition.xz) / float(REPEAT)));
    level_place = place + vec3(ChunkPosition.x - REPEAT * copy.x, ChunkPosition.y - GROUND, ChunkPosition.z - REPEAT * copy.y);
    camera_place = eye;
}
