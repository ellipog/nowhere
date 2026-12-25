#version 330
#extension GL_ARB_separate_shader_objects : require

#include <minecraft:globals.glsl>
#include <backrooms:there.glsl>
#include <camcorder:camera.glsl>

// What somebody sees as they get into the level or out of it, but for where they see it from: plugin/shifts.calx moves the camera, and has the
// same times. Here it rolls over, goes dark, and so on. It comes before the camcorder does anything with the picture.
uniform sampler2D MainSampler;
uniform sampler2D OldSampler;
uniform sampler2D CueSampler;
uniform sampler2D MeterSampler;
uniform sampler2D DepthSampler;

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

const float TURN = 6.2831853;

float clouds(vec2 p) {
    float sum = 0.0;
    float much = 0.5;
    for (int i = 0; i < 5; i++) {
        vec2 a = floor(p);
        vec2 f = fract(p);
        f = f * f * (3.0 - 2.0 * f);
        sum += much * mix(mix(hash(a), hash(a + vec2(1.0, 0.0)), f.x), mix(hash(a + vec2(0.0, 1.0)), hash(a + 1.0), f.x), f.y);
        p = p * 2.03 + 17.0;
        much *= 0.5;
    }
    return sum / 0.97;
}

// What there is to see. Where nothing of the level is there yet it's as dark as a corridor, not the sky.
vec3 main_at(vec2 uv) {
    return in_there(CameraBlockPos) && texture(DepthSampler, uv).r <= 0.0 ? vec3(0.42, 0.38, 0.24) : texture(MainSampler, uv).rgb;
}

// The level's wallpaper, near enough for as long as it's there.
vec3 wallpaper(vec2 p) {
    vec2 g = p * 6.0;
    float x = abs(fract(g.x) - 0.5);
    float line = smoothstep(0.035, 0.015, abs(x - 0.46)) + 0.6 * smoothstep(0.03, 0.01, abs(x - 0.36));
    float arrow = smoothstep(0.05, 0.02, abs(fract(g.y * 0.9 + x * 0.9) - 0.5)) * step(x, 0.22);
    vec3 c = vec3(0.735, 0.655, 0.330) * (0.86 + 0.28 * clouds(p * 2.2 + 5.0));
    c *= 1.0 - 0.13 * line - 0.17 * arrow;
    return mix(c, c * vec3(0.62, 0.55, 0.42), smoothstep(0.60, 0.78, clouds(p * 1.3 + 31.0)));
}

// How far shut a pair of eyes is that shuts at `from`, stays so for `held`, and is open again after that. Each way takes so long.
float blink(float t, float from, float shut, float held, float open) {
    return smoothstep(from, from + shut, t) * (1.0 - smoothstep(from + shut + held, from + shut + held + open, t));
}

void main() {
    Shift s = shift_of(CueSampler, 0, crossed(MeterSampler));
    if (s.kind == 0) {
        discard;
    }
    float t = s.t;
    bool over = s.over;
    float now = seconds();
    vec2 size = vec2(textureSize(MainSampler, 0));
    float wide = size.x / size.y;
    // the camcorder's picture isn't as wide
    float seen = rolls(MeterSampler) ? min(wide, VIDEO.x / VIDEO.y) : wide;
    vec2 p = (texCoord * 2.0 - 1.0) * vec2(wide, 1.0);

    float roll = 0.0;
    float soft = 0.0;
    float two = 0.0;
    float shut = 0.0;
    float light = 1.0;
    float white = 0.0;
    float small = 1.0;
    float swirl = 0.0;
    float rush = 0.0;
    float spins = 0.0;
    float tear = 0.0;
    float paper = 0.0;
    bool old = false;
    vec4 instead = vec4(0.0);

    if (s.kind == COLLAPSE) {
        if (!over) {
            float down = clamp((t - 0.40) / 0.42, 0.0, 1.0);
            roll = 74.0 * down * down * down + 5.0 * sin(t * 7.0) * smoothstep(0.0, 0.4, t) * (1.0 - down);
            roll += t > 0.82 ? 7.0 * exp(-(t - 0.82) * 7.0) * sin((t - 0.82) * 26.0) : 0.0;
            soft = 0.25 * smoothstep(0.0, 0.3, t) + 0.9 * smoothstep(0.85, 1.7, t);
            two = smoothstep(0.9, 1.6, t);
            shut = max(max(0.75 * blink(t, 0.95, 0.16, 0.05, 0.22), 0.9 * blink(t, 1.36, 0.16, 0.03, 0.16)), smoothstep(1.62, 1.92, t));
            light = t > 0.82 ? 1.0 - 0.5 * exp(-(t - 0.82) * 9.0) : 1.0;
        } else {
            roll = 74.0 * (1.0 - smoothstep(1.55, 2.85, t)) + 4.0 * sin(t * 2.6) * smoothstep(1.4, 1.9, t) * (1.0 - smoothstep(2.5, 3.0, t));
            soft = 1.0 - smoothstep(0.5, 2.4, t);
            two = 1.0 - smoothstep(0.6, 2.2, t);
            shut = max(max(1.0 - smoothstep(0.25, 0.60, t) * 0.62, 1.0 - smoothstep(1.02, 1.35, t)) * step(t, 1.02), 0.0);
            shut = t > 0.72 ? max(smoothstep(0.74, 0.90, t) * (1.0 - smoothstep(1.02, 1.36, t)), 0.38 * (1.0 - smoothstep(1.02, 1.36, t))) : shut;
        }
    } else if (s.kind == THROUGH) {
        if (!over) {
            rush = 0.9 * smoothstep(0.30, 0.95, t);
            roll = 9.0 * smoothstep(0.2, 1.1, t);
            light = 1.0 - smoothstep(0.62, 1.10, t);
            tear = 0.6 * exp(-t * 9.0) + 0.5 * smoothstep(0.35, 0.8, t);
        } else {
            rush = 0.8 * (1.0 - smoothstep(0.36, 0.46, t));
            light = smoothstep(0.13, 0.22, t) * (t > 0.44 ? 1.0 - 0.75 * exp(-(t - 0.44) * 6.0) : 1.0);
            roll = -9.0 + (t > 0.44 ? 9.0 * smoothstep(0.95, 1.8, t) + 15.0 * exp(-(t - 0.44) * 5.0) * sin((t - 0.44) * 24.0) : 0.0);
            soft = t > 0.44 ? 0.9 * exp(-(t - 0.44) * 2.4) : 0.0;
        }
    } else if (s.kind == BACKWARDS) {
        if (!over) {
            roll = 5.0 * smoothstep(0.1, 0.9, t);
            light = t > 0.86 ? 1.0 - 0.45 * exp(-(t - 0.86) * 9.0) : 1.0;
            soft = 0.7 * smoothstep(0.9, 1.6, t);
            white = smoothstep(0.95, 1.70, t);
        } else {
            roll = 5.0 * (1.0 - smoothstep(1.0, 2.2, t));
            soft = 0.8 * (1.0 - smoothstep(0.3, 1.5, t));
            white = 1.0 - smoothstep(0.05, 1.05, t);
        }
    } else if (s.kind == BLINKING) {
        shut = over ? max(1.0 - smoothstep(0.16, 0.52, t), blink(t, 0.95, 0.09, 0.04, 0.16)) : max(blink(t, 0.10, 0.09, 0.05, 0.18), smoothstep(0.68, 0.88, t));
        soft = over ? 0.5 * (1.0 - smoothstep(0.2, 0.9, t)) : 0.4 * smoothstep(0.35, 0.8, t);
    } else if (s.kind == DROPPED) {
        if (!over) {
            float turns = clamp((t - 0.30) / 0.46, 0.0, 1.0);
            roll = 6.0 * sin(t * 31.0) * smoothstep(0.05, 0.2, t) * (1.0 - turns) - 450.0 * turns * (0.5 + 0.5 * turns);
            roll += t > 0.76 ? 16.0 * exp(-(t - 0.76) * 9.0) * sin((t - 0.76) * 30.0) : 0.0;
            spins = smoothstep(0.26, 0.34, t);
        } else {
            roll = -90.0 * (1.0 - smoothstep(0.75, 1.20, t)) + 9.0 * sin(t * 17.0) * smoothstep(0.55, 0.75, t) * (1.0 - smoothstep(1.0, 1.55, t));
        }
    } else if (s.kind == EATEN) {
        old = !over;
        tear = over ? 0.0 : 0.25 + 1.6 * smoothstep(0.30, 0.95, t);
        // nothing on the tape
        instead = vec4(0.035, 0.055, 0.62, over ? step(t, 0.42) : step(0.98, t));
    } else if (s.kind == POWER_CUT) {
        if (!over) {
            light = t < 0.12 ? 1.0 : t < 0.20 ? 0.30 : t < 0.36 ? 1.0 : t < 0.42 ? 0.16 : t < 0.47 ? 0.75 : 0.0;
        } else {
            // out there it can take longer until there's something to see
            t -= s.out_ ? 0.35 : 0.0;
            light = t < 0.60 ? 0.0 : t < 0.66 ? 0.55 : t < 0.82 ? 0.02 : t < 0.87 ? 0.80 : t < 0.97 ? 0.05 : t < 1.01 ? 0.60 : t < 1.10 ? 0.22 : mix(0.75, 1.0, smoothstep(1.10, 1.40, t));
        }
    } else if (s.kind == TUNNEL) {
        small = over ? smoothstep(0.02, 0.95, t) : 1.0 - smoothstep(0.05, 1.12, t);
        small = max(small * small, 0.0005);
        swirl = (1.0 - small) * (over ? -1.5 : 1.5);
    } else if (s.kind == PAPERED) {
        paper = over ? 1.0 - smoothstep(0.15, 1.45, t) : smoothstep(0.0, 1.30, t);
    } else if (s.kind == FLICKERS) {
        float beat = floor(now * 15.0);
        float left = over ? 1.0 - t / 1.25 : 1.0;
        old = over && left > 0.0 && hash(vec2(beat, 3.0)) < 0.25 + 0.62 * left;
        tear = over ? 0.55 * max(left, 0.0) * step(0.35, hash(vec2(beat, 5.0))) : 0.2 + 1.0 * smoothstep(0.0, 0.5, t);
        light = !over && hash(vec2(beat, 7.0)) < 0.45 ? 0.35 : 1.0;
        instead = vec4(wallpaper(p) * 0.8, !over && t > 0.15 && hash(vec2(beat, 9.0)) < 0.40 ? 0.80 : 0.0);
    }

    // turned over, and as big as it has to be for none of its edges to show
    float a = roll / 360.0 * TURN;
    vec2 cs = vec2(cos(a), sin(a));
    float fits = min(1.0, min(wide / (seen * abs(cs.x) + abs(cs.y)), 1.0 / (seen * abs(cs.y) + abs(cs.x))));
    fits = mix(fits, 1.0 / sqrt(seen * seen + 1.0), spins);
    vec2 q = mat2(cs.x, cs.y, -cs.y, cs.x) * p * fits;
    float far = length(p);
    if (swirl != 0.0) {
        float b = swirl * exp(-far * 0.7);
        q = mat2(cos(b), sin(b), -sin(b), cos(b)) * q / small;
    }
    if (tear > 0.0) {
        float line = floor(texCoord.y * 240.0);
        float jump = floor(now * 24.0);
        float band = hash(vec2(floor(line / (6.0 + 30.0 * hash(vec2(jump, 1.0)))), jump));
        q.x += tear * (0.05 * (hash(vec2(line, jump + 2.0)) - 0.5) + 0.42 * (band - 0.5) * step(0.62, band));
        q.y += tear * 0.12 * (hash(vec2(jump, 8.0)) - 0.5);
    }
    vec2 uv = q / vec2(wide, 1.0) * 0.5 + 0.5;
    bool outside = small < 1.0 && any(greaterThan(abs(uv - 0.5), vec2(0.5)));
    // not the corners, where the item is that says all this
    if (uv.x < 0.012 && abs(uv.y - 0.5) > 0.486) {
        uv.x = 0.012;
    }

    vec3 c = vec3(0.0);
    if (soft > 0.01 || rush > 0.01) {
        float all = 0.0;
        float some = hash(gl_FragCoord.xy + fract(now) * 61.0);
        for (int i = 0; i < 20; i++) {
            float k = (float(i) + some) / 20.0;
            float turn = k * TURN * 7.0;
            vec2 o = vec2(cos(turn) / wide, sin(turn)) * sqrt(k) * 0.020 * soft;
            // what one falls past goes up
            o.y += rush * (k - 0.5) * 0.16;
            vec2 at = clamp(uv + o, vec2(0.012, 0.0), vec2(1.0));
            c += old ? texture(OldSampler, at).rgb : main_at(at);
            vec2 beside = vec2(0.022 * sin(now * 1.7 + 1.0), 0.006 * sin(now * 2.3)) * two;
            c += two > 0.0 ? main_at(clamp(at + beside, vec2(0.012, 0.0), vec2(1.0))) : vec3(0.0);
            all += two > 0.0 ? 2.0 : 1.0;
        }
        c /= all;
    } else {
        c = old ? texture(OldSampler, uv).rgb : main_at(uv);
    }
    if (outside) {
        // a way down that has no end
        float deep = 1.0 / max(far, 0.02);
        float ring = floor(deep * 1.6 + now * 5.0);
        c = wallpaper(vec2(atan(p.y, p.x) * 1.9, deep * 1.6 + now * 5.0)) * (0.35 + 0.5 * hash(vec2(ring, 4.0))) * smoothstep(9.0, 0.8, deep);
    }
    c = mix(c, instead.rgb, instead.a);
    if (paper > 0.0) {
        // it comes from the edges, in shreds
        float edge = max(abs(p.x) / wide, abs(p.y));
        float grown = paper * 1.75 - (1.0 - edge) * 0.75 - clouds(p * 2.6) * 0.85;
        float on = smoothstep(0.0, 0.012, grown);
        c *= 1.0 - 0.55 * smoothstep(-0.16, 0.0, grown) * (1.0 - on);
        c = mix(c, wallpaper(p) + 0.16 * smoothstep(0.035, 0.0, grown), on);
        c = paper >= 0.999 ? wallpaper(p) : c;
    }
    c = mix(c, vec3(0.99), white * white) + white * (1.0 - white) * 0.6 * c;
    c *= light;
    if (shut > 0.0) {
        float open = (1.0 - shut) * 1.45 - 0.32 * p.x * p.x / (seen * seen) * (1.0 - 0.5 * shut);
        c *= 1.0 - smoothstep(open - 0.30, open + 0.02, abs(p.y + 0.10 * shut));
    }
    fragColor = vec4(clamp(c, 0.0, 1.0), 1.0);
}
