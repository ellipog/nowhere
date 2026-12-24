#version 330
#extension GL_ARB_separate_shader_objects : require

#include <minecraft:globals.glsl>
#include <backrooms:there.glsl>
#include <camcorder:camera.glsl>

// Half the size again, blurred.
uniform sampler2D InSampler;

layout(location = 0) out vec4 fragColor;

void main() {
    if (!in_there(CameraBlockPos)) {
        fragColor = vec4(0.0);
        return;
    }
    ivec2 p = ivec2(gl_FragCoord.xy) * 2;
    vec3 sum = vec3(0.0);
    for (int y = -1; y < 3; y++) {
        for (int x = -1; x < 3; x++) {
            float w = (x == -1 || x == 2 ? 1.0 : 3.0) * (y == -1 || y == 2 ? 1.0 : 3.0) / 64.0;
            sum += w * light_at(InSampler, p + ivec2(x, y));
        }
    }
    fragColor = pack_light(sum);
}
