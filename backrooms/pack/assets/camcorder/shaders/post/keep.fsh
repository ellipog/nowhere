#version 330
#extension GL_ARB_separate_shader_objects : require

#include <minecraft:globals.glsl>
#include <backrooms:there.glsl>
#include <camcorder:camera.glsl>

// The last of the place somebody leaves, for what shows it once more after that.
uniform sampler2D MainSampler;
uniform sampler2D CueSampler;

layout(location = 0) out vec4 fragColor;

void main() {
    Shift s = shift_of(CueSampler, 0, 1000.0);
    if (s.kind == 0 || s.over || s.kind == EATEN && s.t > 0.12) {
        discard;
    }
    fragColor = texelFetch(MainSampler, ivec2(gl_FragCoord.xy), 0);
}
