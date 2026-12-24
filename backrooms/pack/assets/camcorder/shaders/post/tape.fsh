#version 330
#extension GL_ARB_separate_shader_objects : require

#include <minecraft:globals.glsl>
#include <backrooms:there.glsl>
#include <camcorder:camera.glsl>

// The tape: lines that don't line up, brightness that rings, and colour that's late and smeared.
uniform sampler2D InSampler;

layout(location = 0) out vec4 fragColor;

vec3 at(float x, float y) {
    vec2 q = vec2(clamp(x, 0.5, VIDEO.x - 0.5), clamp(y, 0.0, VIDEO.y - 1.0) + 0.5);
    return texture(InSampler, q / VIDEO).rgb;
}

void main() {
    if (!in_there(CameraBlockPos)) {
        fragColor = vec4(0.0);
        return;
    }
    float t = seconds();
    float field = floor(t * 59.94);
    float x = gl_FragCoord.x;
    float y = floor(gl_FragCoord.y);
    float line = VIDEO.y - 1.0 - y;

    float off = (hash(vec2(line, field)) - 0.5) * 0.30;
    off += 0.32 * wander(line * 0.21 + field * 0.73, 26.0);
    off += 0.50 * wander(line * 0.045 + t * 3.0, 21.0);
    // the top leans
    off += 6.0 * exp(-line / 7.0) * wander(t * 5.0, 22.0);

    // where the heads change over, at the very bottom
    float low = smoothstep(VIDEO.y - 9.0, VIDEO.y - 2.0, line);
    off += low * low * (46.0 + 14.0 * wander(line * 0.45 + field * 0.37, 23.0)) + low * 5.0 * wander(line * 0.9 + field, 25.0);
    float noisy = low * 0.36;

    // now and then a crease goes by
    float spell = floor(t / 23.0);
    float in_ = (t - (spell + 0.15 + 0.7 * hash(vec2(spell, 31.0))) * 23.0) / 1.1;
    if (in_ > 0.0 && in_ < 1.0) {
        float band = abs(line - mix(VIDEO.y + 30.0, -30.0, in_)) / 17.0;
        float in_band = smoothstep(1.0, 0.2, band);
        off += in_band * (10.0 + 22.0 * wander(line * 0.31 + field, 24.0));
        noisy += in_band * in_band * 0.30;
    }

    float px = x + off;

    // brightness: soft, then sharpened again by the machine, which leaves an edge beside every edge
    float near = 0.0;
    float wide = 0.0;
    float near_all = 0.0;
    float wide_all = 0.0;
    for (int i = -6; i <= 6; i++) {
        float d = float(i);
        float v = at(px + d, y).r;
        float a = exp(-d * d / 2.6);
        float b = exp(-(d + 1.6) * (d + 1.6) / 11.0);
        near += v * a;
        near_all += a;
        wide += v * b;
        wide_all += b;
    }
    near /= near_all;
    wide /= wide_all;
    float luma = near + (near - wide) * 0.75;

    // colour: a tenth as sharp, a little to the right, and shared with the line above
    vec2 chroma = vec2(0.0);
    float all = 0.0;
    for (int i = -7; i <= 7; i++) {
        float d = float(i) * 2.0;
        float w = exp(-d * d / 70.0);
        chroma += (at(px - 3.5 + d, y).gb + at(px - 3.5 + d, y + 1.0).gb + at(px - 3.5 + d, y + 2.0).gb) * w;
        all += 3.0 * w;
    }
    chroma = chroma / all - 0.5;
    chroma *= 1.0 + 0.10 * (hash(vec2(line, field + 3.0)) - 0.5);
    chroma *= 1.0 - noisy;

    // bits of tape that are gone
    float gone = hash(vec2(floor(line / 1.0), field + 11.0));
    if (gone > 0.99935) {
        float from = hash(vec2(line, field + 12.0)) * VIDEO.x;
        float run = (x - from) / 60.0;
        if (run > 0.0 && run < 1.0) {
            luma = mix(luma, 0.92, (1.0 - run) * step(0.25, hash(vec2(floor(x / 3.0), line + field))));
        }
    }
    // noise: a bright start that dies away to the right
    if (noisy > 0.01) {
        float cell = floor(px / 2.0);
        float streak = 0.0;
        for (int i = 0; i < 9; i++) {
            float d = float(i);
            float h = hash(vec2(cell - d, line * 1.7 + field));
            streak = max(streak, step(1.0 - 0.13 * noisy, h) * exp(-d * 0.42) * (0.55 + 0.45 * hash(vec2(cell - d, field))));
        }
        luma = mix(luma * (1.0 - 0.15 * noisy), 0.90, streak * min(noisy * 1.8, 1.0));
        luma += (hash(vec2(floor(px), line + field * 3.0)) - 0.5) * 0.25 * noisy;
    }

    // the lamps beat against the shutter
    luma *= 1.0 + 0.014 * sin((line / VIDEO.y) * 6.2832 * 1.15 + t * 2.1);

    fragColor = vec4(luma, chroma + 0.5, 1.0);
}
