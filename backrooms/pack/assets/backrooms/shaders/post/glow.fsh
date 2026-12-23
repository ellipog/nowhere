#version 330
#extension GL_ARB_separate_shader_objects : require

#include <minecraft:globals.glsl>
#include <backrooms:light.glsl>

// Lamps glow, as they do in tired eyes.
uniform sampler2D InSampler;
uniform sampler2D Glow1Sampler;
uniform sampler2D Glow2Sampler;
uniform sampler2D Glow3Sampler;
uniform sampler2D Glow4Sampler;

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

void main() {
    vec3 c = texelFetch(InSampler, ivec2(gl_FragCoord.xy), 0).rgb;
    bool lamp = c.r > 0.997 && c.g > 0.55;
    vec3 glow = spread_light(Glow1Sampler, texCoord) * 0.055;
    glow += spread_light(Glow2Sampler, texCoord) * 0.060;
    glow += spread_light(Glow3Sampler, texCoord) * 0.070;
    glow += spread_light(Glow4Sampler, texCoord) * 0.085;
    glow = 1.0 - exp(-glow * vec3(1.0, 0.93, 0.76));
    c = sqrt(1.0 - (1.0 - c * c) * (1.0 - glow));
    vec2 d = texCoord * 2.0 - 1.0;
    c *= 1.0 - 0.13 * smoothstep(0.5, 2.0, dot(d, d));
    c += (hash(gl_FragCoord.xy) - 0.5) / 255.0;
    // a camcorder that looks at this still has to know the lamps
    fragColor = vec4(clamp(c, 0.0, 1.0), 1.0);
    fragColor.r = lamp ? 1.0 : min(fragColor.r, 0.985);
}
