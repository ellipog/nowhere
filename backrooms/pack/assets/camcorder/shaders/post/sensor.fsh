#version 330
#extension GL_ARB_separate_shader_objects : require

#include <minecraft:globals.glsl>
#include <backrooms:there.glsl>
#include <camcorder:camera.glsl>

// The sensor: glow, the camera's own curve, and brightness apart from colour, as video keeps them.
uniform sampler2D VideoSampler;
uniform sampler2D MeterSampler;
uniform sampler2D Glow1Sampler;
uniform sampler2D Glow2Sampler;
uniform sampler2D Glow3Sampler;
uniform sampler2D Glow4Sampler;
uniform sampler2D SmearSampler;
uniform sampler2D HeldSampler;

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

vec3 curve(vec3 x) {
    // straight at first, then a knee, then white
    vec3 y = 1.0 - exp(-x * 1.18);
    y = pow(y, vec3(1.0 / 2.05));
    return mix(y, y * y * (3.0 - 2.0 * y), 0.34);
}

void main() {
    if (!in_there(CameraBlockPos)) {
        fragColor = vec4(0.0);
        return;
    }
    ivec2 p = ivec2(gl_FragCoord.xy);
    float e = exposure(MeterSampler);
    vec3 c = light_at(VideoSampler, p) * e;
    c += spread_light(Glow1Sampler, texCoord) * 0.10;
    c += spread_light(Glow2Sampler, texCoord) * 0.09;
    c += spread_light(Glow3Sampler, texCoord) * vec3(0.10, 0.085, 0.060);
    c += spread_light(Glow4Sampler, texCoord) * vec3(0.12, 0.095, 0.060);
    c += light_at(SmearSampler, ivec2(p.x / 2, 0)) * vec3(0.080, 0.074, 0.066);

    vec2 d = (texCoord * 2.0 - 1.0) * vec2(1.0, 0.80);
    c *= 1.0 - 0.34 * smoothstep(0.35, 1.75, dot(d, d));

    // it never gets the white quite right under lamps like these
    c *= vec3(0.985, 1.0, 1.07);
    c = curve(max(c, 0.0));
    c = mix(vec3(dot(c, vec3(0.299, 0.587, 0.114))), c, 0.84);

    float y = dot(c, vec3(0.299, 0.587, 0.114));
    vec3 yuv = vec3(0.045 + 0.94 * y, (c.b - y) * 0.564 + 0.5, (c.r - y) * 0.713 + 0.5);

    // the picture before hangs on for a fiftieth of a second, however many there are in one
    vec4 held = texelFetch(HeldSampler, p, 0);
    if (held.a > 0.5) {
        float since = unpack_number(texelFetch(MeterSampler, ivec2(2, 0), 0).rgb);
        yuv = mix(yuv, held.rgb, exp(-since / 0.021));
        yuv += (hash(vec2(p) + fract(seconds() * 7.0) * 83.0) - 0.5) / 255.0;
    }
    fragColor = vec4(yuv, 1.0);
}
