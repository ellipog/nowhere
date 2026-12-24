#version 330
#extension GL_ARB_separate_shader_objects : require

#include <minecraft:dynamictransforms.glsl>
#include <minecraft:oit.glsl>
#include <backrooms:alive.glsl>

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
    vec4 c = texture(Sampler0, uv);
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
