#version 330
#extension GL_ARB_separate_shader_objects : require

#include <minecraft:globals.glsl>
#include <backrooms:there.glsl>
#include <camcorder:camera.glsl>

// Puts what shift.fsh made of the picture in its place.
uniform sampler2D InSampler;
uniform sampler2D CueSampler;

layout(location = 0) out vec4 fragColor;

void main() {
    if (texelFetch(CueSampler, ivec2(0, 0), 0).r < 0.002) {
        discard;
    }
    fragColor = texelFetch(InSampler, ivec2(gl_FragCoord.xy), 0);
}
