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
#include <backrooms:there.glsl>
#include <backrooms:pieces.glsl>
#include <backrooms:cables.glsl>
#include <backrooms:sparks.glsl>
#include <backrooms:moves.glsl>
#define CORNERS_ONLY
#include <backrooms:sheet.glsl>
#include <backrooms:passing.glsl>
#ifdef ALPHA_CUTOUT
#include <backrooms:matter.glsl>
#endif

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
// How far the camera is into a wall one can walk through, from 0 to 1. It's dark in there
layout(location = 14) flat out float level_through;
#ifdef ALPHA_CUTOUT
// Where what one sees is seen from, for what's close
layout(location = 12) flat out vec3 level_from;
// What it's of: see matter.glsl
layout(location = 13) flat out vec4 level_matter;
#endif
uniform sampler2D Sampler0;

// Stains and such repeat after this many blocks, a whole number of pieces and of sections. The carpet is at GROUND.
const int REPEAT = 240;
const int GROUND = 64;

// Whether a corner is of what the game shows for one of the states that the level's blocks have. Those are a hundredth of a pixel off, see
// tools/odd.calx.
bool as_ever(vec3 point) {
    vec3 off = abs(point * 16.0 - round(point * 16.0));
    return all(greaterThan(off, vec3(0.004))) && all(lessThan(off, vec3(0.016)));
}

int byte_of(uint word, int n) {
    return int((word >> uint(8 * n)) & 255u);
}

vec4 point_of(int shape, int corner) {
    return uintBitsToFloat(texelFetch(TerrainVertexBuffer, shape + corner * PER_BAKED_FACE_VERTEX_INCREMENT));
}

void main() {
    int corner = gl_VertexIndex & 3;
    int at = BufferStartOffsets.x + (gl_VertexIndex >> 2) * PER_FACE_INCREMENT;
    uvec4 face = texelFetch(TerrainVertexBuffer, at);
    uvec4 more = texelFetch(TerrainVertexBuffer, at + 1);

    int shape = BufferStartOffsets.y + int(more.y) * PER_BAKED_FACE_INCREMENT;
    vec4 point = point_of(shape, corner);
    uv = vec2(point.w, uintBitsToFloat(texelFetch(TerrainVertexBuffer, shape + corner * PER_BAKED_FACE_VERTEX_INCREMENT + 1).x));

    // Fifteenths of a block, and up to 7 of them below nothing, for plants that stand a little off
    vec3 place = point.xyz + (vec3(byte_of(face.x, 0), byte_of(face.x, 1), byte_of(face.x, 2)) - 7.0) / 15.0;
    ivec3 block = ChunkPosition + ivec3(byte_of(face.x, 0), byte_of(face.x, 1), byte_of(face.x, 2)) / 15;
    bool inside = in_there(CameraBlockPos);
    vec2 pixel = uv * vec2(TextureSize);
    ivec2 sheet;
    bool ours = find_level(Sampler0, uv, sheet);
#ifdef ALPHA_CUTOUT
    // only what's drawn with the furniture has any of this
    vec2 off = fract(pixel);
    bool moves = inside && is_moving(off);
    if (moves) {
        float time = GameTime * 1200.0;
        if (abs(off.x - SWAYS) < 0.02) {
            float hangs = max(float(GROUND + 3 - ChunkPosition.y) - place.y, 0.0);
            float one = float(pick(block.xz, 83u) & 255u) * 0.0245;
            place.xz += hangs * (0.6 + 0.4 * hangs) * (0.026 * sin(time * 1.31 + one) * vec2(sin(one * 3.0), cos(one * 3.0)) + 0.012 * sin(time * vec2(2.17, 1.93) + one * 5.0));
        } else {
            vec3 middle = vec3(block - ChunkPosition) + 0.5;
            vec3 a = point_of(shape, 0).xyz;
            vec3 b = point_of(shape, 1).xyz;
            vec3 c = point_of(shape, 2).xyz;
            if (abs(off.x - BACKS) < 0.02) {
                vec3 mid = (a + c) * 0.5 + vec3(block - ChunkPosition);
                place = mid + (place - mid) * MIRROR_WIDER - normalize(cross(b - a, c - b)) * MIRROR_IN;
            } else if (off.x > 0.5) {
                // it hangs in front of its wall, which says which way that is
                vec3 out_ = (a + c) * 0.5 - 0.5;
                vec3 front = abs(out_.x) > abs(out_.z) ? vec3(sign(out_.x), 0.0, 0.0) : vec3(0.0, 0.0, sign(out_.z));
                middle += front * CAMERA_OUT;
                vec3 to = vec3(CameraBlockPos - ChunkPosition) - CameraOffset - middle;
                place = middle + around(place - middle, vec3(0.0, 1.0, 0.0), camera_turn(block.xz, to, front, time) / 6.2831853);
            } else {
                // about the way it's flat
                vec3 n = abs(cross(b - a, c - b));
                vec3 axis = n.x > n.y && n.x > n.z ? vec3(1.0, 0.0, 0.0) : n.y > n.z ? vec3(0.0, 1.0, 0.0) : vec3(0.0, 0.0, 1.0);
                place = middle + around(place - middle, axis, fan_at(block.xz, time, off.x < 0.12));
            }
        }
    }
#endif
    vec3 eye = place + vec3(ChunkPosition - CameraBlockPos) + CameraOffset;
    gl_Position = ProjMat * ModelViewMat * vec4(eye, 1.0);
    if (inside ? !ours && as_ever(point.xyz) : ours) {
        // the other look of a state that has two
        gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
    }

#ifdef ALPHA_CUTOUT
    level_matter = vec4(0.0);
    // only as far as level.glsl has any use for it, as there are a lot of corners
    if (inside && ours && dot(eye, eye) < 900.0) {
        level_matter = matter_of(pixel - vec2(sheet));
    }
    level_from = vec3(0.0);
    if (inside && dot(eye, eye) < 64.0) {
        vec4 center = inverse(ProjMat * ModelViewMat) * vec4(0.0, 0.0, 1.0, 0.0);
        level_from = abs(center.w) > 1e-9 ? center.xyz / center.w : vec3(0.0);
    }
#endif

    float shade = float(byte_of(face.z, corner)) / 255.0;
    tint = vec4(vec3(byte_of(face.y, 1), byte_of(face.y, 2), byte_of(face.y, 3)) / 255.0 * shade, 1.0);
#ifndef OIT_ALPHA_ONLY
    uint lit = (corner < 2 ? face.w : more.x) >> uint(16 * (corner & 1));
    tint *= sample_lightmap(Sampler2, vec2(byte_of(lit, 0), byte_of(lit, 1)) / 255.0);
#endif

    away = vec2(fog_spherical_distance(eye), fog_cylindrical_distance(eye));
    // Sections fade in when they load, but never right by the camera
    shown = mix(1.0, ChunkVisibility, clamp(length(eye) / 16.0 - 1.0, 0.0, 1.0));

    camera_place = eye;
    level_sets = -1;
    level_base = ivec2(0);
    level_place = vec3(0.0);
    level_lit = 0.0;
    level_area = vec2(0.0);
    level_flash = vec3(0.0);
    level_dark = vec2(0.0);
    level_through = 0.0;
    if (!inside) {
        // nothing of the level is out here
        return;
    }

    if (ours && CameraBlockPos.y >= GROUND && CameraBlockPos.y < GROUND + 3) {
        level_through = smoothstep(0.02, 0.5, into_a_wall(Sampler0, sheet, CameraBlockPos.xz, -CameraOffset.xz));
    }

    // Whole numbers first, or places far out would be too coarse. They divide towards 0, so they're moved above it
    level_base = ((ChunkPosition.xz + REPEAT * 200000) / REPEAT - 200000) * REPEAT;
    level_place = place + vec3(ChunkPosition - ivec3(level_base.x, GROUND, level_base.y));
#ifdef ALPHA_CUTOUT
    level_lit = moves ? pow((off.y - 0.25) * 2.0, 2.0) : hidden_light(pixel);
#endif
    level_area = area_at(block.xz, place.xz + vec2(ChunkPosition.xz - block.xz));
    level_sets = sets_around(block.xz);
    level_flash = sparks_at(block.xz, place - vec3(block.x - ChunkPosition.x, GROUND - ChunkPosition.y, block.z - ChunkPosition.z), GameTime * 1200.0);
#ifndef OIT_ALPHA_ONLY
    // which lightmap.fsh left there
    level_dark = texelFetch(Sampler2, ivec2(0, 8), 0).rg;
#endif
}
