// The lamps, and what's left to see by when they go out. The level uses this, and so do the players and things in it.

float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

// The first two kinds of `stain`, worked out. Whoever is in a mirror or a puddle is drawn without the picture those are in, and what one
// sees of them has to end where the glass or the water does. tools/noise.calx makes the picture with the same numbers.
float blotches(vec2 at, float cells, int octaves, float seed) {
    float sum = 0.0;
    float all_ = 0.0;
    float much = 1.0;
    for (int i = 0; i < octaves; i++) {
        vec2 q = fract(at) * cells;
        vec2 a = floor(q);
        vec2 f = q - a;
        f *= f * (3.0 - 2.0 * f);
        vec2 b = mod(a + 1.0, cells);
        float one = seed + 17.0 * float(i);
        sum += much * mix(mix(hash(a + one), hash(vec2(b.x, a.y) + one), f.x), mix(hash(vec2(a.x, b.y) + one), hash(b + one), f.x), f.y);
        all_ += much;
        much *= 0.55;
        cells *= 2.0;
    }
    return clamp((sum / all_ - 0.5) * 1.9 + 0.5, 0.0, 1.0);
}

float stain_r(vec2 at) {
    return blotches(at, 4.0, 7, 101.0);
}

float stain_g(vec2 at) {
    return blotches(at, 9.0, 6, 211.0);
}

// How much of a pixel `wide` across a line covers, `off` away from its middle.
float line_cover(float off, float half_, float wide) {
    return clamp((min(off + 0.5 * wide, half_) - max(off - 0.5 * wide, -half_)) / wide, 0.0, 1.0);
}

vec3 to_linear(vec3 c) {
    return c * c * (c * 0.305306011 + 0.682171111) + c * 0.012522878;
}

vec3 to_srgb(vec3 c) {
    return max(1.055 * pow(max(c, 0.0), vec3(1.0 / 2.4)) - 0.055, 0.0);
}

// The picture's curve, which the camcorder undoes to get the light back.
const float EXPOSURE = 1.45;

vec3 expose(vec3 c) {
    return to_srgb(1.0 - exp(-c * EXPOSURE));
}

// The colour of what a cable throws on what's around it.
const vec3 SPARK = vec3(0.58, 0.77, 1.10);

// What it's like in the level at the moment.
struct Now {
    // How much of the area here is dead lamps, standing water, tiles, and a ward, and then a hotel and a cellar. At most one of
    // them isn't 0.
    vec4 area;
    float hotel;
    float cellar;
    // How much of it has no paper and no carpet.
    float other;
    // The colour of its lamps, next to the usual ones.
    vec3 tint;
    // How far the lamps are out, from 0 to 1. The plugin says so.
    float dark;
    // How far on the camcorder's lamp is, and where it points.
    float lamp;
    vec3 ahead;
    // In seconds.
    float time;
    // How much of the light of the lamps that work is there, and of those that flicker.
    vec2 on;
    // The way to a cable that sparks, as long as it's bright.
    vec3 flash;
};

// How far on the bad lamps are, from 0 to 1.
float flicker(float time) {
    float slot = floor(time * 11.0);
    float spell = hash(vec2(floor(time * 0.37), 7.0));
    float on = hash(vec2(slot, 3.0));
    float buzz = 0.93 + 0.07 * sin(time * 47.0);
    if (spell < 0.42) {
        return buzz;
    }
    return on < 0.42 ? 0.05 : on < 0.60 ? 0.45 * buzz : buzz;
}

// As the lights go out each lamp goes at a moment of its own, and stutters before it does. They come back the same way.
float still_on(ivec2 lamp, float dark, float time) {
    float left = (0.14 + 0.60 * hash(vec2(lamp) + 0.5) - dark) / 0.16;
    if (left <= 0.0 || left >= 1.0) {
        return clamp(left, 0.0, 1.0);
    }
    return hash(vec2(floor(time * 24.0), float(lamp.x * 7 + lamp.y))) < left ? 1.0 : 0.06;
}

// How bright a lamp is. `kind` is 1 for one that works, 2 for a bad one and 3 for a dead one, and `lamp` is where it is.
float lamp_on(int kind, ivec2 lamp, Now now) {
    float on = kind == 1 ? step(now.area.x * 1.04, hash(vec2(lamp) + 9.0)) : kind == 2 ? flicker(now.time) : 0.0;
    return on * still_on(lamp, now.dark, now.time);
}

// `area` is what kind it is and how much of it, `dark` how far the lamps are out, and how much of the area the camera is in has
// dead ones.
Now now_at(vec2 area, vec2 dark, vec3 ahead, float time) {
    Now now;
    int kind = int(area.x + 0.5);
    now.area = area.y * vec4(equal(ivec4(kind), ivec4(1, 2, 3, 4)));
    now.hotel = kind == 5 ? area.y : 0.0;
    now.cellar = kind == 6 ? area.y : 0.0;
    now.other = kind > 2 ? area.y : 0.0;
    now.tint = mix(vec3(1.0), kind == 5 ? vec3(0.86, 0.68, 0.46) : vec3(0.70, 0.78, 0.80), now.hotel + now.cellar);
    now.dark = dark.x;
    now.lamp = max(smoothstep(0.62, 0.92, dark.x), smoothstep(0.45, 0.85, dark.y));
    now.ahead = ahead;
    now.time = time;
    // all of the lamps together, a little unsteady while they go
    float left = 1.0 - smoothstep(0.14, 0.86, dark.x);
    left *= mix(1.0, 0.72 + 0.28 * hash(vec2(floor(time * 24.0), 5.0)), smoothstep(0.0, 0.2, dark.x));
    now.on = left * vec2(1.0 - 0.99 * now.area.x, flicker(time));
    now.flash = vec3(0.0);
    return now;
}

// The camcorder's own lamp, on a surface that faces `n`. `eye` is where that is from the camera.
vec3 camera_lamp(vec3 eye, vec3 n, Now now) {
    if (now.lamp <= 0.0) {
        return vec3(0.0);
    }
    float far = dot(eye, eye);
    vec3 way = eye / sqrt(max(far, 1e-4));
    float c = dot(way, now.ahead);
    // a small lamp with a small mirror behind it: bright in the middle, a ring, and a little all around
    float beam = 0.70 * smoothstep(0.900, 0.995, c) + 0.30 * smoothstep(0.780, 0.905, c) + 0.035 * smoothstep(0.2, 0.9, c);
    // its battery isn't new
    float spell = hash(vec2(floor(now.time * 0.23), 21.0));
    beam *= spell < 0.22 && fract(now.time * 0.23) < 0.30 && hash(vec2(floor(now.time * 13.0), 23.0)) < 0.45 ? 0.25 : 0.96 + 0.04 * sin(now.time * 9.0);
    beam *= 1.0 + 0.10 * sin(sqrt(max(1.0 - c, 0.0)) * 60.0);
    return now.lamp * vec3(1.0, 0.84, 0.56) * 11.0 * beam * (0.12 + 0.88 * max(-dot(n, way), 0.0)) / (2.6 + far);
}

// The air is stale, and hides a little of what's `far` away. `lit` is how much light there is.
vec3 through_air(vec3 c, float far, float lit, Now now) {
    float haze = 1.0 - exp(-max(far - 2.0, 0.0) * 0.011);
    vec3 air = mix(vec3(0.42, 0.36, 0.17), now.hotel > 0.0 ? vec3(0.30, 0.17, 0.09) : now.cellar > 0.0 ? vec3(0.27, 0.30, 0.30) : vec3(0.36, 0.38, 0.32), now.other) * 0.75;
    return mix(c, air, haze * clamp(lit * 1.4, 0.05 * now.on.x, 1.0));
}
