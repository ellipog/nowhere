#version 330
#extension GL_ARB_separate_shader_objects : require

#include <minecraft:globals.glsl>
#include <backrooms:there.glsl>
#include <camcorder:camera.glsl>

// Which way somebody goes in or out, since when, and when it was last said. plugin/shifts.calx has an item before them that says so, which
// item.vsh puts in a corner.
uniform sampler2D MainSampler;
uniform sampler2D LastSampler;

layout(location = 0) out vec4 fragColor;

void main() {
    ivec2 size = textureSize(MainSampler, 0);
    vec3 a = texelFetch(MainSampler, ivec2(2, 2), 0).rgb * 255.0;
    vec3 b = texelFetch(MainSampler, ivec2(2, size.y - 3), 0).rgb * 255.0;
    const vec2 CUE = vec2(151.0, 67.0);
    float says = distance(a.rg, CUE) < 0.8 ? a.b : distance(b.rg, CUE) < 0.8 ? b.b : 0.0;
    vec4 last = texelFetch(LastSampler, ivec2(0, 0), 0);
    if (gl_FragCoord.x > 2.0) {
        fragColor = says > 0.5 ? vec4(pack_number(GameTime), 1.0) : texelFetch(LastSampler, ivec2(2, 0), 0);
        return;
    }
    if (says < 0.5 && seconds_since(texelFetch(LastSampler, ivec2(2, 0), 0).rgb) < 1.2) {
        // it can be gone for a moment as they get somewhere else, and nothing is seen of it from inside of a block
        says = last.r * 255.0;
    }
    if (gl_FragCoord.x < 1.0) {
        fragColor = vec4(says / 255.0, 0.0, 0.0, 1.0);
        return;
    }
    bool begins = says > 0.5 && abs(last.r * 255.0 - says) > 0.5;
    fragColor = begins ? vec4(pack_number(GameTime), 1.0) : texelFetch(LastSampler, ivec2(1, 0), 0);
}
