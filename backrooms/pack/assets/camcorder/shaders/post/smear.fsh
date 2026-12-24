#version 330
#extension GL_ARB_separate_shader_objects : require

#include <minecraft:globals.glsl>
#include <backrooms:there.glsl>
#include <camcorder:camera.glsl>

// Bright lamps leave a line all the way up and down the sensor. This adds each column up.
uniform sampler2D InSampler;
uniform sampler2D MeterSampler;

layout(location = 0) out vec4 fragColor;

void main() {
    if (!rolls(MeterSampler)) {
        fragColor = vec4(0.0);
        return;
    }
    vec3 sum = vec3(0.0);
    for (int x = -14; x <= 14; x++) {
        float w = exp(-float(x * x) / 72.0) / 15.0;
        for (int y = 0; y < 60; y++) {
            vec3 c = light_at(InSampler, ivec2(int(gl_FragCoord.x) + x, y * 4 + 2));
            sum += w * max(c - 4.0, 0.0);
        }
    }
    fragColor = pack_light(sum / 60.0);
}
