#version 330
#extension GL_ARB_separate_shader_objects : require

#include <minecraft:globals.glsl>
#include <backrooms:light.glsl>

// The lamps, and what they make too bright to look at.
uniform sampler2D InSampler;

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

void main() {
    vec2 texel = 1.0 / vec2(textureSize(InSampler, 0));
    vec3 sum = vec3(0.0);
    for (int y = 0; y < 2; y++) {
        for (int x = 0; x < 2; x++) {
            vec3 c = texture(InSampler, texCoord + (vec2(float(x), float(y)) * 2.0 - 1.0) * texel).rgb;
            float lamp = c.r > 0.997 && c.g > 0.55 ? 6.0 : 0.0;
            sum += c * c * (lamp + 0.5 * smoothstep(0.80, 0.98, c.r));
        }
    }
    fragColor = pack_light(sum / 4.0);
}
