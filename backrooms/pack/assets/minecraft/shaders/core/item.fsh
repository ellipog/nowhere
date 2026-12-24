#version 330
#extension GL_ARB_separate_shader_objects : require

#include <minecraft:dynamictransforms.glsl>
#include <minecraft:oit.glsl>
#include <backrooms:alive.glsl>
#include <backrooms:doorway.glsl>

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

#ifndef OIT_ALPHA_ONLY
layout(location = 0) out vec4 fragColor;
#endif

void main() {
    if (lit.w > 1.5) {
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
#ifndef OIT_ALPHA_ONLY
    float grain = max(length(dFdx(eye)), length(dFdy(eye)));
    ivec2 corner;
    // only a doorway has a color of its own
    if (color.rgb != vec3(1.0) && lit.w < 0.5 && find_level(Sampler0, uv, corner) && within(uv * vec2(textureSize(Sampler0, 0)) - vec2(corner), DOORWAY)) {
        vec3 ahead = -vec3(ModelViewMat[0][2], ModelViewMat[1][2], ModelViewMat[2][2]);
        fragColor = vec4(through_door(Sampler0, corner, color.rgb, eye, normal, CameraOffset, CameraBlockPos, grain, lit.xy, ahead, GameTime * 1200.0), 1.0);
#ifdef OIT_ACCUMULATE
        fragColor = sampleColorForAccumulation(fragColor);
#endif
        return;
    }
#endif
    vec4 c = texture(Sampler0, uv);
    ivec2 sheet;
    if (c.a < 1.0 && find_level(Sampler0, uv, sheet)) {
        // the see-through pixels there only tell the game how to draw furniture
        c.a = 1.0;
    }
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
