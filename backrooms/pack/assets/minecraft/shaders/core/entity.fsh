#version 330
#extension GL_ARB_separate_shader_objects : require

#include <minecraft:dynamictransforms.glsl>
#include <minecraft:fog.glsl>
#include <minecraft:oit.glsl>
#include <backrooms:outdoors.glsl>
#include <backrooms:lamps.glsl>
#include <backrooms:alive.glsl>
#include <backrooms:glass.glsl>
#include <backrooms:water.glsl>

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
layout(location = 11) in vec3 daylight;

#ifndef OIT_ALPHA_ONLY
layout(location = 0) out vec4 fragColor;
#endif

void main() {
    float over_floor = float(CameraBlockPos.y - 64) - CameraOffset.y;
    vec2 in_floor = on_floor(eye, from, over_floor, vec2(CameraBlockPos.xz % 240) - CameraOffset.xz);
    float wide = max(max(length(dFdx(in_floor)), length(dFdy(in_floor))), 0.0005);
    vec2 on_glass = vec2(0.5);
    if (glass.x > 0.5) {
        // only what the mirror shows, and none of the flames, which are out of a picture that's a lot bigger than a skin
        if (textureSize(Sampler0, 0).x > 512 || glass.x < 3.0 && !in_mirror(eye, from, glass, over_floor, GameTime * 1200.0)) {
            discard;
        }
        if (glass.x > 5.5) {
            on_glass = on_hanging(eye, from, glass, over_floor);
            if (any(greaterThan(abs(on_glass - 0.5), vec2(0.5)))) {
                discard;
            }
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
    if (glass.x > 2.5 && glass.x < 3.5 || glass.x > 5.5) {
        float much;
        if (glass.x > 5.5) {
            // nothing where the silver has gone
            much = 1.0 - silver_gone(on_glass, stain_g(on_glass * 0.55 + glass.w * 7.0));
        } else {
            // as much as the floor there shows
            much = shown_of(area, normalize(eye - from), in_floor, wide);
            // Right under whoever looks that's themself, whom they'd hardly make out otherwise
            much *= dot(eye.xz, eye.xz) < 1.4 ? 1.7 : 1.0;
        }
#ifdef NO_OVERLAY
        // what one wears isn't see-through, so only some of its pixels are there
        if (hash(gl_FragCoord.xy + fract(GameTime * 1200.0) * 61.0) > much) {
            discard;
        }
#else
        c.a *= much;
#endif
    }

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
#ifdef GLINT
    vec3 glint = GlintAlpha * texture(GlintSampler, glint_uv).rgb;
#else
    vec3 glint = vec3(0.0);
#endif
    if (lit.w > 1.5) {
        c.rgb = outdoors(mix(over.rgb, c.rgb * shade, over.a), daylight, glint, eye);
#ifdef OIT_ACCUMULATE
        c = sampleColorForAccumulation(c);
#endif
        fragColor = c;
        return;
    }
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
        // the mirrors on the walls are old
        c.rgb *= glass.x > 5.5 ? (0.74 + 0.24 * stain_r(on_glass * 0.21 + glass.w * 3.0)) * GLASS_TINT : glass.x > 0.5 ? GLASS_TINT : vec3(1.0);
    }
    c.rgb += glint * glint;
#ifdef OIT_ACCUMULATE
    c = sampleColorForAccumulation(c);
#endif
    fragColor = c;
#endif
}
