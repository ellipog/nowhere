#version 330
#extension GL_ARB_separate_shader_objects : require

#include <minecraft:globals.glsl>
#include <backrooms:there.glsl>
#include <camcorder:camera.glsl>

uniform sampler2D InSampler;

layout(location = 0) out vec4 fragColor;

void main() {
    if (!in_there(CameraBlockPos)) {
        fragColor = vec4(0.0);
        return;
    }
    fragColor = texelFetch(InSampler, ivec2(gl_FragCoord.xy), 0);
}
