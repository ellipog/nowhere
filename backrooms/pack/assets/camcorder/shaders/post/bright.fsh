#version 330
#extension GL_ARB_separate_shader_objects : require

#include <minecraft:globals.glsl>
#include <backrooms:there.glsl>
#include <camcorder:camera.glsl>

// What's bright enough to spill over, at half the size.
uniform sampler2D VideoSampler;
uniform sampler2D MeterSampler;

layout(location = 0) out vec4 fragColor;

void main() {
    if (!in_there(CameraBlockPos)) {
        fragColor = vec4(0.0);
        return;
    }
    ivec2 p = ivec2(gl_FragCoord.xy) * 2;
    float e = exposure(MeterSampler);
    vec3 sum = vec3(0.0);
    for (int y = -1; y < 3; y++) {
        for (int x = -1; x < 3; x++) {
            float w = (x == -1 || x == 2 ? 1.0 : 3.0) * (y == -1 || y == 2 ? 1.0 : 3.0) / 64.0;
            vec3 c = light_at(VideoSampler, p + ivec2(x, y)) * e;
            float l = max(c.r, max(c.g, c.b));
            sum += w * c * (0.05 + smoothstep(0.9, 3.5, l));
        }
    }
    fragColor = pack_light(sum);
}
