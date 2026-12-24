#version 330
#extension GL_ARB_separate_shader_objects : require

#include <minecraft:dynamictransforms.glsl>
#include <minecraft:oit.glsl>
#include <backrooms:lamps.glsl>
#include <backrooms:alive.glsl>
#include <backrooms:glass.glsl>

uniform sampler2D Sampler0;
#ifdef DISSOLVE
uniform sampler2D DissolveMaskSampler;
#endif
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
layout(location = 8) in vec2 plain;
layout(location = 9) flat in vec4 glass;
layout(location = 10) flat in vec3 from;

#ifndef OIT_ALPHA_ONLY
layout(location = 0) out vec4 fragColor;
#endif

void main() {
    if (glass.x > 0.5) {
        // only what the mirror shows, and none of the flames, which are out of a picture that's a lot bigger than a skin
        if (textureSize(Sampler0, 0).x > 512 || glass.x < 3.0 && !in_mirror(eye, from, glass, float(CameraBlockPos.y - 64) - CameraOffset.y, GameTime * 1200.0)) {
            discard;
        }
    }
    vec4 c = texture(Sampler0, uv);
#ifdef OIT_ADDITIVE
    c.a = min(c.a, 0.99);
#endif
#ifdef ALPHA_CUTOUT
    if (c.a < ALPHA_CUTOUT) {
        discard;
    }
#endif

    vec4 tint = color;
#ifdef DISSOLVE
    if (tint.a < texture(DissolveMaskSampler, uv).a) {
        discard;
    }
    // what isn't gone yet is whole
    tint.a = 1.0;
#endif
    c *= tint * ColorModulator;
#ifdef GLINT
    c.a = max(c.a, GlintAlpha);
#endif

#ifdef OIT_ALPHA_ONLY
    executeAlphaOnlyPhase(gl_FragCoord.z, c.a);
#else
    vec3 n = normalize(normal + 1e-9);
    float shade = plain.x;
#ifdef PER_FACE_LIGHTING
    // thin things are lit on both sides
    if (!gl_FrontFacing) {
        n = -n;
        shade = plain.y;
    }
#endif
    c.rgb = mix(over.rgb, c.rgb, over.a);

    bool screen = lit.w > 0.5;
#ifdef EMISSIVE
    screen = true;
#endif
    if (screen) {
        c.rgb = min(c.rgb * shade, vec3(0.98));
    } else {
        vec3 ahead = -vec3(ModelViewMat[0][2], ModelViewMat[1][2], ModelViewMat[2][2]);
        c.rgb = in_the_level(c.rgb, eye, n, lit.z, now_at(area, lit.xy, ahead, GameTime * 1200.0));
        c.rgb *= glass.x > 0.5 ? GLASS_TINT : vec3(1.0);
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
