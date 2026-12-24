#version 330
#extension GL_ARB_separate_shader_objects : require

#include <minecraft:dynamictransforms.glsl>
#include <minecraft:oit.glsl>
#if !defined(OIT_ALPHA_ONLY) && !defined(GLINT)
// only what's drawn as it is needs all of that
#define LEVEL
#define ROOMS_ONLY
#endif
#include <backrooms:lamps.glsl>
#include <backrooms:alive.glsl>
#ifdef LEVEL
#include <backrooms:pieces.glsl>
#include <backrooms:level.glsl>
#include <backrooms:room.glsl>
#endif

uniform sampler2D Sampler0;
#ifdef GLINT
uniform sampler2D GlintSampler;
#endif

layout(location = 0) in vec4 color;
layout(location = 1) in vec4 over;
layout(location = 2) in vec2 uv;
layout(location = 3) in vec2 glint_uv;
layout(location = 4) in vec3 eye;
layout(location = 5) in vec3 normal;
layout(location = 6) in vec2 area;
layout(location = 7) flat in vec4 lit;
layout(location = 8) in float plain;
layout(location = 9) flat in vec4 deep;
layout(location = 10) flat in vec4 wide;
layout(location = 11) flat in vec3 origin;

#ifndef OIT_ALPHA_ONLY
layout(location = 0) out vec4 fragColor;
#endif

#ifdef LEVEL
// What's of the level itself, if it's any of that.
bool of_level(out vec4 c) {
    vec3 px = dFdx(eye);
    vec3 py = dFdy(eye);
    ivec2 corner;
    c = vec4(0.0);
    if (lit.w == 1.0 || lit.w == 2.0 || color.rgb == vec3(1.0) || !find_level(Sampler0, uv, corner)) {
        return false;
    }
    vec3 ahead = -vec3(ModelViewMat[0][2], ModelViewMat[1][2], ModelViewMat[2][2]);
    float time = GameTime * 1200.0;
    if (lit.w == 3.0) {
        vec3 facing = normalize(cross(px, py) + 1e-12);
        facing *= dot(facing, eye) > 0.0 ? -1.0 : 1.0;
        c = vec4(as_a_block(Sampler0, corner, to_linear(texture(Sampler0, uv).rgb), eye, facing, plain, CameraOffset, CameraBlockPos, now_at(area, lit.xy, ahead, time)), 1.0);
        return true;
    }
    bool rooms = lit.w == 4.0 || lit.w == 5.0;
    vec2 part = (uv * vec2(textureSize(Sampler0, 0)) - vec2(corner) - DOORWAY.xy) / DOORWAY.zw;
    if (!rooms && (any(lessThan(part, vec2(-0.06))) || any(greaterThan(part, vec2(1.06))))) {
        return false;
    }
    Start start;
    if (rooms) {
        start = from_here(origin, CameraOffset, CameraBlockPos + (lit.w == 5.0 ? shift_of(color.rgb) : ivec3(0)));
    } else if (lit.w > 5.5) {
        if (lit.w == 7.0 && abs(part.x - 0.5) * 2.0 > opening(time)) {
            discard;
        }
        start = from_here(eye, CameraOffset, CameraBlockPos + shift_of(color.rgb));
        start.far = length(eye - origin);
    } else {
        start = from_there(color.rgb, origin, eye, CameraOffset, CameraBlockPos);
    }
    float far;
    c = vec4(along(Sampler0, corner, start, origin, eye - origin, px, py, !rooms, lit.xy, ahead, time, far), 1.0);
    if (rooms) {
        if (far < 0.0) {
            discard;
        }
        // a little before what's there
        vec4 at = vec4(origin + normalize(eye - origin) * (far * 0.9998 - 0.0012), 1.0);
        float depth = dot(deep, at) / dot(wide, at);
        gl_FragDepth = abs(gl_FragCoord.z - 0.25) < 0.05 ? depth : depth * 0.5 + 0.5;
    }
    return true;
}
#endif

void main() {
    gl_FragDepth = gl_FragCoord.z;
#ifdef LEVEL
    vec4 level;
    if (of_level(level)) {
#ifdef OIT_ACCUMULATE
        level = sampleColorForAccumulation(level);
#endif
        fragColor = level;
        return;
    }
#endif
    if (lit.w > 3.5) {
        discard;
    }
    if (lit.w > 1.5 && lit.w < 2.5) {
        // what tells the camcorder that someone reads. record.fsh knows this color
#ifdef OIT_ALPHA_ONLY
        discard;
#else
        fragColor = vec4(17.0, 91.0, 203.0, 255.0) / 255.0;
#endif
        return;
    }
    if (all(lessThan(abs(color.rgb * 255.0 - vec3(4.0, 5.0, 6.0)), vec3(0.4)))) {
        // the lamp in a copier. All the way up in its red, so the camcorder has it glow
#ifdef OIT_ALPHA_ONLY
        executeAlphaOnlyPhase(gl_FragCoord.z, 1.0);
#else
        fragColor = vec4(1.0, 1.0, 0.93, 1.0);
#ifdef OIT_ACCUMULATE
        fragColor = sampleColorForAccumulation(fragColor);
#endif
#endif
        return;
    }
    vec4 c = texture(Sampler0, uv);
#ifdef LEVEL
    ivec2 sheet;
    if (c.a < 1.0 && find_level(Sampler0, uv, sheet)) {
        // the see-through pixels there only tell the game how to draw furniture
        c.a = 1.0;
    }
#endif
#ifdef ALPHA_CUTOUT
    if (c.a < ALPHA_CUTOUT) {
        discard;
    }
#endif
    c *= color * ColorModulator;
#ifdef GLINT
    c.a = max(c.a, GlintAlpha);
#endif

#ifdef OIT_ALPHA_ONLY
    executeAlphaOnlyPhase(gl_FragCoord.z, c.a);
#else
    c.rgb = mix(over.rgb, c.rgb, over.a);
    if (lit.w > 0.5) {
        c.rgb *= plain;
    } else {
        vec3 ahead = -vec3(ModelViewMat[0][2], ModelViewMat[1][2], ModelViewMat[2][2]);
        c.rgb = in_the_level(c.rgb, eye, normalize(normal + 1e-9), lit.z, now_at(area, lit.xy, ahead, GameTime * 1200.0));
    }
#ifdef GLINT
    vec3 glint = GlintAlpha * texture(GlintSampler, glint_uv).rgb;
    c.rgb += glint * glint;
#endif
#ifdef OIT_ACCUMULATE
    c = sampleColorForAccumulation(c);
#endif
    fragColor = c;
#endif
}
