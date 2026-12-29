#version 420
#extension GL_ARB_separate_shader_objects : require

// Colours the faces of the world's blocks. The Backrooms' own are drawn by level.glsl, and the rest as the game would.

#include <minecraft:globals.glsl>
#include <minecraft:terrainglobals.glsl>
#include <minecraft:fog.glsl>
#include <minecraft:texture_sampling.glsl>
#include <minecraft:oit.glsl>
#include <backrooms:pieces.glsl>
#ifdef ALPHA_CUTOUT
#include <backrooms:cables.glsl>
#include <backrooms:sparks.glsl>
#endif
#include <backrooms:lamps.glsl>
#include <backrooms:water.glsl>
#include <backrooms:level.glsl>

uniform sampler2D Sampler0;
#ifdef CHECK_WATER_MASK
uniform sampler2D WaterMaskSampler;
#endif
#ifdef IMPROVED_FOG
uniform sampler2D SkySampler;
#ifdef CLOUDS_IN_FOG
uniform sampler2D CloudsSampler;
uniform sampler2D CloudsDepthSampler;
#endif
#endif

layout(location = 0) in vec4 tint;
layout(location = 1) in vec2 uv;
layout(location = 2) in vec2 away;
layout(location = 3) in float shown;
layout(location = 4) in vec3 level_place;
layout(location = 5) in vec3 camera_place;
layout(location = 6) flat in ivec2 level_base;
layout(location = 7) in float level_lit;
layout(location = 8) in vec2 level_area;
layout(location = 9) flat in vec2 level_dark;
// Which furniture is around, or -1 outside of the level
layout(location = 10) flat in int level_sets;
layout(location = 11) in vec3 level_flash;
#ifdef ALPHA_CUTOUT
layout(location = 12) flat in vec3 level_from;
layout(location = 13) flat in vec4 level_matter;
layout(location = 14) flat in ivec4 level_cast;
const bool CASTS = ALPHA_CUTOUT < 0.3;
#endif

#ifndef OIT_ALPHA_ONLY
layout(location = 0) out vec4 fragColor;

// What's behind the world here: the fog's colour, or with better fog the sky and the clouds.
vec3 behind() {
    vec3 color = FogColor.rgb;
#ifdef IMPROVED_FOG
    ivec2 pixel = ivec2(gl_FragCoord.xy);
    color = texelFetch(SkySampler, pixel, 0).rgb;
#ifdef CLOUDS_IN_FOG
    vec4 cloud = texelFetch(CloudsSampler, pixel, 0);
    // the cloud's colour has its cover multiplied in already
    if (gl_FragCoord.z >= texelFetch(CloudsDepthSampler, pixel, 0).r) {
        color = color * (1.0 - cloud.a) + cloud.rgb;
    }
#endif
#endif
    return color;
}

vec3 in_fog(vec3 color) {
    float near = linear_fog_value(away.x, FogEnvironmentalStart, FogEnvironmentalEnd);
    float edge = linear_fog_value(away.y, FogRenderDistanceStart, FogRenderDistanceEnd);
    // the last of the fog, and the edge of what's loaded, go over into what's behind them
    float gone = max(smoothstep(0.9, 1.0, near), edge);
    vec3 back = gone > 0.0 || shown < 1.0 ? behind() : FogColor.rgb;
    return mix(back, mix(color, mix(FogColor.rgb, back, gone), max(near, edge)), shown);
}
#endif

#ifndef ALPHA_CUTOUT
// It's only ever further off than it is, so the game still leaves out what's behind something else before any of this is worked out
layout(depth_less) out float gl_FragDepth;
#endif

void main() {
#ifndef ALPHA_CUTOUT
    gl_FragDepth = gl_FragCoord.z;
#endif
#ifdef ALPHA_CUTOUT
    if (CASTS && level_cast.y > 0) {
        // the shade of what can turn
        float dark = 0.0;
        ivec2 sheet;
        if (find_level(Sampler0, uv, sheet)) {
            Now now = now_at(level_area, level_dark, vec3(0.0, 0.0, 1.0), GameTime * 1200.0);
            dark = shade_of(Sampler0, sheet, level_place, level_matter.xyz, level_base, level_cast, now) * shown * smoothstep(26.0, 18.0, length(camera_place));
        }
        if (level_matter.y > 0.5) {
            // what a wet floor shows isn't in the shade of anything
            vec2 on = on_floor(camera_place, vec3(0.0), float(CameraBlockPos.y - 64) - CameraOffset.y, vec2(CameraBlockPos.xz % 240) - CameraOffset.xz);
            dark *= 1.0 - shown_of(level_area, normalize(camera_place), on, 0.002);
        }
        // the first of the game's passes for improved transparency leaves out less than 0.01, and then the others have to
        if (dark < 0.0101) {
            discard;
        }
#ifdef OIT_ALPHA_ONLY
        executeAlphaOnlyPhase(gl_FragCoord.z, dark);
#else
        fragColor = vec4(0.0, 0.0, 0.0, dark);
#ifdef OIT_ACCUMULATE
        fragColor = sampleColorForAccumulation(fragColor);
#endif
#endif
        return;
    }
#endif
#if !defined(OIT) && !defined(OIT_ALPHA_ONLY)
    // Taken before anything branches, or they're nonsense along the edges of blocks
    vec3 px = dFdx(camera_place);
    vec3 py = dFdy(camera_place);
    vec2 tx = dFdx(uv);
    vec2 ty = dFdy(uv);
#ifdef ALPHA_CUTOUT
    // for what a wet floor shows: where on the floor one sees it, from the camera
    float over_it = float(CameraBlockPos.y - 64) - CameraOffset.y;
    vec3 on_it = vec3(on_floor(vec3(camera_place.x, -camera_place.y, camera_place.z), vec3(0.0), over_it, vec2(0.0)), -over_it).xzy;
    vec3 on_x = dFdx(on_it);
    vec3 on_y = dFdy(on_it);
#endif
    ivec2 corner;
#ifdef ALPHA_CUTOUT
    if (!CASTS && level_sets >= 0 && find_level(Sampler0, uv, corner)) {
#else
    if (level_sets >= 0 && find_level(Sampler0, uv, corner)) {
#endif
        if (within(uv * vec2(textureSize(Sampler0, 0)) - vec2(corner), DOORWAY)) {
            // inside of a wall that somebody walks through. The camcorder has only static in there, and meter.fsh knows it by this
            fragColor = vec4(1.0, 0.0, 2.0, 255.0) / 255.0;
            return;
        }
#ifdef ALPHA_CUTOUT
        vec2 dark = level_dark;
        // the floor as one sees it there
        vec3 floor_place = vec3(0.0);
        ivec2 floor_cell = ivec2(0);
        vec2 floor_area = vec2(0.0);
        if (dark.x > 1.5) {
            dark.x -= 2.0;
            go = SHOWN;
            floor_place = vec3(vec2(CameraBlockPos.xz - level_base) - CameraOffset.xz + on_it.xz, 0.0).xzy;
            floor_cell = ivec2(floor(floor_place.xz));
            floor_area = area_at(level_base + floor_cell, floor_place.xz - vec2(floor_cell));
            if (shown_of(floor_area, normalize(on_it), floor_place.xz, max(max(length(on_x), length(on_y)), 0.0005)) <= 0.0) {
                discard;
            }
        }
#endif
        vec3 ahead = -vec3(ModelViewMat[0][2], ModelViewMat[1][2], ModelViewMat[2][2]);
#ifndef ALPHA_CUTOUT
        vec2 dark = level_dark;
#endif
        Now now = now_at(level_area, dark, ahead, GameTime * 1200.0);
        now.flash = level_flash;
#ifdef ALPHA_CUTOUT
        seen_from = level_from;
        matter = level_matter;
#endif
#ifdef ALPHA_CUTOUT
        vec2 on_sheet = uv;
        vec3 place = level_place;
        vec3 eye = camera_place;
        int sets = level_sets;
        // it's in a loop so that all of this is in the program only once
        for (int left = go == SHOWN ? 2 : 1; left > 0; left--) {
            vec3 c = draw_level(Sampler0, corner, on_sheet, place, level_base, eye, level_lit, sets, px, py, tx, ty, now);
            fragColor = vec4(c, 1.0);
            if (left == 2) {
                // the air on the way, as for all that's mirrored
                float far = max(length(camera_place) - length(on_it), 0.0);
                shown_there = mix(c, vec3(0.30, 0.26, 0.13) * min(c.r * 2.0, 1.0), 1.0 - exp(-far * 0.02));
                go = SHOWS;
                // anywhere in the carpet's part of the texture
                on_sheet = (vec2(corner) + vec2(1280.0, 256.0)) / vec2(textureSize(Sampler0, 0));
                place = floor_place;
                eye = on_it;
                sets = sets_around(level_base + floor_cell);
                px = on_x;
                py = on_y;
                now = now_at(floor_area, dark, ahead, GameTime * 1200.0);
                now.flash = sparks_at(level_base + floor_cell, vec3(floor_place.xz - vec2(floor_cell), 0.0).xzy, GameTime * 1200.0);
                seen_from = vec3(0.0);
                matter = vec4(0.0);
            }
        }
#else
        fragColor = vec4(draw_level(Sampler0, corner, uv, level_place, level_base, camera_place, level_lit, level_sets, px, py, tx, ty, now), 1.0);
#endif
#ifndef ALPHA_CUTOUT
        // Water and polished floors are as deep as what they show, so somebody's image stands before that and only there. See puddles.calx
        float dist = length(camera_place);
        gl_FragDepth = gl_FragCoord.z * dist / (dist + in_floor);
#endif
        return;
    }
#endif

    vec2 pixel = 1.0 / vec2(TextureSize);
    vec4 color = tint * (UseRgss == 1 ? sampleRGSS(Sampler0, uv, pixel) : sampleNearest(Sampler0, uv, pixel));
#ifdef ALPHA_CUTOUT
    if (color.a < ALPHA_CUTOUT) {
        discard;
    }
#endif
#ifdef CHECK_WATER_MASK
    if (gl_FragCoord.z <= texelFetch(WaterMaskSampler, ivec2(gl_FragCoord.xy), 0).r) {
        discard;
    }
#endif

#ifdef OIT_ALPHA_ONLY
    executeAlphaOnlyPhase(gl_FragCoord.z, color.a);
#else
    fragColor = vec4(in_fog(color.rgb), color.a);
#ifdef OIT_ACCUMULATE
    fragColor = sampleColorForAccumulation(fragColor);
#endif
#endif
}
