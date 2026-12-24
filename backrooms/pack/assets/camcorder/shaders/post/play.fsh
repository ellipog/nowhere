#version 330
#extension GL_ARB_separate_shader_objects : require

#include <minecraft:globals.glsl>
#include <backrooms:there.glsl>
#include <camcorder:camera.glsl>

// Played back in the middle of the screen, in the shape it was filmed.
uniform sampler2D InSampler;
uniform sampler2D MeterSampler;

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

vec3 smooth_at(vec2 at) {
    vec2 i = floor(at - 0.5);
    vec2 f = at - 0.5 - i;
    vec2 w0 = f * (-0.5 + f * (1.0 - 0.5 * f));
    vec2 w1 = 1.0 + f * f * (-2.5 + 1.5 * f);
    vec2 w2 = f * (0.5 + f * (2.0 - 1.5 * f));
    vec2 w3 = f * f * (-0.5 + 0.5 * f);
    vec2 w12 = w1 + w2;
    vec2 p0 = (i - 0.5) / VIDEO;
    vec2 p12 = (i + 0.5 + w2 / w12) / VIDEO;
    vec2 p3 = (i + 2.5) / VIDEO;
    vec3 c = texture(InSampler, p12).rgb * w12.x * w12.y;
    c += texture(InSampler, vec2(p12.x, p0.y)).rgb * w12.x * w0.y;
    c += texture(InSampler, vec2(p12.x, p3.y)).rgb * w12.x * w3.y;
    c += texture(InSampler, vec2(p0.x, p12.y)).rgb * w0.x * w12.y;
    c += texture(InSampler, vec2(p3.x, p12.y)).rgb * w3.x * w12.y;
    float all = w12.x * w12.y + w12.x * w0.y + w12.x * w3.y + w0.x * w12.y + w3.x * w12.y;
    return c / all;
}

void main() {
    if (!rolls(MeterSampler)) {
        // the picture stays as it is
        discard;
    }
    vec2 px = fwidth(texCoord);
    float shape = (px.y / px.x) / (VIDEO.x / VIDEO.y);
    vec2 at = (texCoord - 0.5) * vec2(max(shape, 1.0), max(1.0 / shape, 1.0)) + 0.5;
    if (any(lessThan(at, vec2(0.0))) || any(greaterThan(at, vec2(1.0)))) {
        fragColor = vec4(0.0, 0.0, 0.0, 1.0);
        return;
    }
    vec3 yuv = smooth_at(at * VIDEO);
    float line = at.y * VIDEO.y;
    // every other line is a sixtieth of a second older
    float y = yuv.r * (1.0 - 0.022 * (0.5 + 0.5 * cos(line * 3.14159265)));
    vec2 c = yuv.gb - 0.5;
    vec3 rgb = vec3(y + 1.402 * c.y, y - 0.344 * c.x - 0.714 * c.y, y + 1.773 * c.x);
    rgb += (hash(gl_FragCoord.xy + fract(seconds()) * 61.0) - 0.5) / 255.0;
    fragColor = vec4(clamp(rgb, 0.0, 1.0), 1.0);
}
