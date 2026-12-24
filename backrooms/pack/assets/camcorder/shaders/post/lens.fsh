#version 330
#extension GL_ARB_separate_shader_objects : require

#include <minecraft:globals.glsl>
#include <backrooms:there.glsl>
#include <camcorder:camera.glsl>

// What the lens sees: a little bulged, red and blue not quite in the same place, by an unsteady hand.
uniform sampler2D InSampler;
// What it saw last.
uniform sampler2D KeptSampler;

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

// What the game shows where nothing of the level is, which is the color of its fog. For a moment that's so far off, after someone got
// somewhere else. It's as dark as a corridor instead.
const vec3 NOTHING = vec3(23.0, 31.0, 48.0) / 255.0;

// Down where the lifts' cars are that's black.
bool nothing(vec3 c) {
    return all(lessThan(abs(c - NOTHING), vec3(0.002))) || CameraBlockPos.y < 32 && c == vec3(0.0);
}

vec3 light_of(vec3 c) {
    if (nothing(c)) {
        return vec3(0.170, 0.140, 0.062);
    }
    vec3 l = mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
    l = -log(1.0 - min(l, 0.96)) / 1.45;
    // Only a lamp is as red as can be
    if (c.r > 0.997 && c.g > 0.55) {
        l = 13.0 * l / max(l.r, 0.01);
    }
    return l;
}

// Whether there's nothing in most of the picture yet, as the level is still on its way to someone who got somewhere far off. It's the color
// of the game's fog then, which has nothing to do with this place.
bool nothing_yet(ivec2 size) {
    const vec2 AT[8] = vec2[8](vec2(0.10, 0.50), vec2(0.25, 0.80), vec2(0.50, 0.50), vec2(0.40, 0.15), vec2(0.60, 0.90), vec2(0.10, 0.90), vec2(0.50, 0.70), vec2(0.30, 0.35));
    int none = 0;
    int same = 0;
    vec3 first;
    for (int i = 0; i < 8; i++) {
        vec3 c = texelFetch(InSampler, ivec2(AT[i] * vec2(size)), 0).rgb;
        first = i == 0 ? c : first;
        none += nothing(c) ? 1 : 0;
        same += c == first ? 1 : 0;
    }
    return none > 4 || same == 8;
}

vec2 bend(vec2 p, float by) {
    float r2 = dot(p, p);
    return p * (1.0 + by * r2);
}

void main() {
    if (!in_there(CameraBlockPos)) {
        fragColor = vec4(0.0);
        return;
    }
    float t = seconds();
    vec2 size = vec2(textureSize(InSampler, 0));
    if (nothing_yet(ivec2(size))) {
        // the last picture stays as it was
        fragColor = texelFetch(KeptSampler, ivec2(gl_FragCoord.xy), 0);
        return;
    }
    float screen = size.x / size.y;
    float wide = VIDEO.x / VIDEO.y;
    vec2 p = (texCoord * 2.0 - 1.0) * vec2(wide, 1.0);

    // the hand
    float turn = 0.0095 * wander(t * 0.31, 5.0) + 0.0018 * wander(t * 1.7, 6.0);
    vec2 sway = vec2(wander(t * 0.53, 1.0) + 0.35 * wander(t * 1.9, 2.0), wander(t * 0.61, 3.0) + 0.35 * wander(t * 2.3, 4.0)) * 0.0095;
    // zoomed in a little: no camcorder sees as wide as one's eyes
    p = mat2(cos(turn), sin(turn), -sin(turn), cos(turn)) * p * 0.86 * min(1.0, screen / wide) + sway;

    // the lens, no further out than the picture goes
    float edge = 1.0 + 0.050 * (wide * wide + 1.0);
    float k = 0.050;
    vec2 g = bend(p, k) / edge;
    vec2 r = bend(p, k + 0.0011) / edge;
    vec2 b = bend(p, k - 0.0011) / edge;

    // it looks for its focus now and then
    float hunt = floor(t / 17.0);
    float at = t - (hunt + 0.2 + 0.6 * hash(vec2(hunt, 9.0))) * 17.0;
    float soft = 1.0 + 3.2 * exp(-at * at * 9.0) * step(0.35, hash(vec2(hunt, 10.0)));

    vec2 texel = vec2(wide / screen, 1.0) * 0.86 / VIDEO / 3.0 * soft;
    vec3 sum = vec3(0.0);
    vec2 to_uv = vec2(0.5 / screen, 0.5);
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            vec2 o = vec2(float(x), float(y)) * texel;
            sum.r += light_of(texture(InSampler, r * to_uv + 0.5 + o).rgb).r;
            sum.g += light_of(texture(InSampler, g * to_uv + 0.5 + o).rgb).g;
            sum.b += light_of(texture(InSampler, b * to_uv + 0.5 + o).rgb).b;
        }
    }
    fragColor = pack_light(sum / 9.0);
}
