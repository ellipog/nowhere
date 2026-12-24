// What the shader draws on the furniture itself: paintings, the numbers of rooms, a pendulum and a fire.

// 1 within a rectangle, from `low` to `high`, with an edge as wide as a pixel.
float square(vec2 q, vec2 low, vec2 high, float wide) {
    vec2 off = min(q - low, high - q);
    return clamp(min(off.x, off.y) / wide + 0.5, 0.0, 1.0);
}

// A person as they are in here: a head, a body and legs, all of them square. `q` is from between the feet up, 1 high.
float person(vec2 q, float wide) {
    float all = square(q, vec2(-0.125, 0.75), vec2(0.125, 1.0), wide);
    all = max(all, square(q, vec2(-0.25, 0.375), vec2(0.25, 0.75), wide));
    return max(all, square(q, vec2(-0.125, 0.0), vec2(0.125, 0.375), wide));
}

// The level itself, by somebody who had seen it. Whoever stands at the end of it is closer every time one looks.
vec3 painted_hall(vec2 a, float one, float wide, float time) {
    vec2 v = a - vec2(0.667 + 0.10 * (one - 0.5), 0.47);
    vec2 k = abs(v) / vec2(0.62, 0.42);
    float near = max(k.x, k.y);
    float z = 1.0 / max(near, 0.09);
    vec3 c;
    if (near < 0.10) {
        c = vec3(0.050, 0.040, 0.012);
    } else if (k.x > k.y) {
        // walls, with ways out of them
        c = vec3(0.50, 0.38, 0.13) * (0.80 + 0.2 * step(0.0, v.x));
        float way = fract(z * 0.62 + (v.x > 0.0 ? 0.37 : 0.0));
        c *= way < 0.34 && v.y / near > -0.30 ? 0.22 : 1.0;
        c *= 1.0 - 0.3 * smoothstep(0.36, 0.40, v.y / near);
    } else if (v.y < 0.0) {
        c = vec3(0.46, 0.42, 0.28);
        c = mix(c, vec3(1.05, 0.98, 0.72), step(abs(v.x) / near, 0.15) * step(0.55, fract(z * 0.8)));
    } else {
        c = vec3(0.24, 0.18, 0.07) * (0.8 + 0.7 * exp(-abs(v.x) / near * 4.0) * step(0.5, fract(z * 0.8)));
    }
    c *= exp(-0.10 * z);
    float come = fract(time / 900.0 + one);
    float high = mix(0.05, 0.40, come * come);
    vec2 stands = vec2(v.x + 0.02, 0.05 + 0.62 * high - v.y) / high;
    return mix(c, vec3(0.010, 0.008, 0.006), 0.94 * person(stands, wide / high));
}

// A door that stands open in the sea.
vec3 painted_sea(vec2 a, vec3 b, float one, float wide) {
    float sky = a.y / 0.55;
    vec3 c = mix(vec3(0.075, 0.105, 0.135), vec3(0.42, 0.27, 0.13), pow(clamp(sky, 0.0, 1.0), 2.2));
    c *= 0.8 + 0.5 * smoothstep(0.35, 0.7, b.r) * (1.0 - sky * 0.5);
    float x = a.x - 0.62 - 0.15 * (one - 0.5);
    if (a.y > 0.55) {
        float down = (a.y - 0.55) / 0.45;
        float wave = sin((a.y - 0.55) * 260.0 / (0.25 + down) + b.g * 14.0 + sin(a.x * 23.0) * 1.3);
        c = mix(vec3(0.24, 0.17, 0.10), vec3(0.020, 0.045, 0.055), pow(down, 0.45)) * (0.85 + 0.35 * wave * (0.4 + b.b));
        // its light on the water
        c += vec3(0.75, 0.55, 0.20) * exp(-abs(x + 0.02 * wave) * 26.0) * (0.55 + 0.45 * wave) * (1.0 - 0.7 * down) * step(0.63, a.y);
    }
    c = mix(c, vec3(0.030, 0.022, 0.015), square(a, vec2(0.62 + 0.15 * (one - 0.5) - 0.058, 0.34), vec2(0.62 + 0.15 * (one - 0.5) + 0.058, 0.64), wide));
    return mix(c, vec3(1.0, 0.82, 0.38), square(a, vec2(0.62 + 0.15 * (one - 0.5) - 0.044, 0.355), vec2(0.62 + 0.15 * (one - 0.5) + 0.044, 0.64), wide));
}

// Hills, and a house where one window is lit.
vec3 painted_hills(vec2 a, vec3 b, float one, float wide) {
    vec3 c = mix(vec3(0.16, 0.19, 0.18), vec3(0.50, 0.42, 0.26), smoothstep(0.0, 0.5, a.y)) * (0.85 + 0.4 * b.r);
    for (int i = 0; i < 4; i++) {
        float k = float(i);
        float ridge = 0.40 + 0.12 * k + 0.050 * sin(a.x * (3.1 + k * 1.7) + one * 40.0 + k * 2.1) + 0.018 * sin(a.x * (9.0 + 4.0 * k) + k);
        vec3 hill = mix(vec3(0.20, 0.22, 0.17), vec3(0.055, 0.070, 0.025), k / 3.0) * (0.75 + 0.55 * b.g);
        c = mix(c, hill, smoothstep(-wide, wide, a.y - ridge));
        if (i == 1) {
            vec2 at = a - vec2(0.45 + 0.35 * one, ridge - 0.01);
            float house = square(at, vec2(-0.050, -0.060), vec2(0.050, 0.030), wide);
            house = max(house, clamp((0.070 - abs(at.x) * 0.9 + at.y + 0.055) / wide, 0.0, 1.0) * step(at.y, -0.055) * step(-0.125, at.y));
            c = mix(c, vec3(0.055, 0.035, 0.025), house);
            c = mix(c, vec3(1.0, 0.72, 0.24), square(at, vec2(0.012, -0.040), vec2(0.030, -0.018), wide));
        }
    }
    return c;
}

// Somebody important, whose eyes someone took out.
vec3 painted_person(vec2 a, vec3 b, float one, float wide) {
    vec3 c = vec3(0.060, 0.040, 0.022) * (0.6 + 1.1 * exp(-3.0 * distance(a, vec2(0.62, 0.42)))) * (0.7 + 0.8 * b.r);
    vec3 coat = one < 0.4 ? vec3(0.055, 0.022, 0.018) : one < 0.7 ? vec3(0.025, 0.045, 0.040) : vec3(0.030, 0.030, 0.045);
    c = mix(c, coat * (0.8 + 0.5 * b.g), square(a, vec2(0.34, 0.70), vec2(0.99, 1.2), wide));
    c = mix(c, vec3(0.42, 0.40, 0.33), square(a, vec2(0.61, 0.70), vec2(0.72, 0.86), wide));
    c = mix(c, vec3(0.14, 0.015, 0.012), square(a, vec2(0.645, 0.72), vec2(0.685, 0.95), wide));
    // the face is eight by eight, as faces are
    vec2 q = (a - vec2(0.485, 0.31)) / 0.36 * 8.0;
    if (all(greaterThan(q, vec2(0.0))) && all(lessThan(q, vec2(8.0)))) {
        vec2 at = floor(q);
        vec3 skin = vec3(0.40, 0.22, 0.13) * (0.86 + 0.24 * hash(at + floor(one * 90.0)));
        vec3 hair = (one < 0.5 ? vec3(0.045, 0.024, 0.012) : vec3(0.11, 0.10, 0.09)) * (0.8 + 0.5 * hash(at + 31.0));
        bool top = at.y < 2.0 || at.y < 3.0 && (at.x < 1.0 || at.x > 6.0);
        vec3 f = top ? hair : skin;
        if (at.y == 4.0 && (at.x == 1.0 || at.x == 2.0 || at.x == 5.0 || at.x == 6.0)) {
            f = vec3(0.012, 0.008, 0.006);
        }
        if (at.y == 6.0 && at.x > 1.0 && at.x < 6.0) {
            f = one < 0.5 ? hair : skin * 0.55;
        }
        // it's lit from the left
        c = f * mix(1.15, 0.55, q.x / 8.0);
        // and there's a scratch over the eyes
        float scratch = abs(q.y - 4.5 - 0.5 * sin(q.x * 2.3 + one * 9.0));
        c = mix(c, vec3(0.30, 0.25, 0.17), 0.7 * smoothstep(0.20, 0.10, scratch) * step(0.4, b.b));
    }
    return c;
}

// Stairs that go down, and on.
vec3 painted_stairs(vec2 a, vec3 b, float one, float wide) {
    vec2 v = a - vec2(0.667, 0.40);
    vec3 c = vec3(0.30, 0.27, 0.20) * (0.8 + 0.4 * b.r) * (1.0 - 0.35 * a.y);
    float arch = max(abs(v.x) - 0.30, -0.28 - v.y);
    if (arch < 0.0) {
        // each step is lower and smaller than the one before it
        float down = clamp((0.62 - v.y) / 0.86, 0.02, 1.0);
        float n = 1.4 / (1.04 - down);
        float step_ = floor(n);
        c = mix(vec3(0.30, 0.25, 0.17), vec3(0.11, 0.09, 0.06), step(0.45, fract(n))) * exp(-0.30 * step_);
        c = abs(v.x) > 0.30 - 0.20 * down ? vec3(0.16, 0.13, 0.09) * exp(-3.4 * down) : c;
    }
    return c * mix(1.0, 0.4, smoothstep(0.012, 0.0, abs(arch)));
}

// One chair, in a room with nothing else.
vec3 painted_chair(vec2 a, vec3 b, float one, float wide) {
    float corner_ = 0.40 + 0.5 * one;
    float floor_ = 0.63 + 0.16 * abs(a.x - corner_);
    vec3 c = a.y > floor_ ? vec3(0.16, 0.10, 0.045) : a.x < corner_ ? vec3(0.17, 0.19, 0.14) : vec3(0.27, 0.29, 0.21);
    float pool = exp(-14.0 * dot((a - vec2(0.68, 0.80)) * vec2(1.0, 2.2), (a - vec2(0.68, 0.80)) * vec2(1.0, 2.2)));
    c *= 0.45 + 0.4 * b.r + 1.6 * pool;
    vec2 at = a - vec2(0.68, 0.80);
    float chair = square(at, vec2(-0.075, -0.150), vec2(0.075, -0.125), wide);
    chair = max(chair, square(at, vec2(-0.075, -0.330), vec2(-0.055, 0.030), wide));
    chair = max(chair, square(at, vec2(0.055, -0.125), vec2(0.072, 0.030), wide));
    chair = max(chair, square(at, vec2(0.020, -0.125), vec2(0.034, -0.010), wide));
    chair = max(chair, square(at, vec2(-0.075, -0.330), vec2(0.010, -0.250), wide));
    c *= 1.0 - 0.5 * square(at - vec2(0.05, 0.02), vec2(-0.09, 0.0), vec2(0.12, 0.030), 0.03);
    return mix(c, vec3(0.045, 0.024, 0.014) * (0.7 + 0.6 * b.g), chair);
}

// `q` is from 0 to 1 to the right and down, and `one` says which it is. `wide` is how much of its width a pixel has.
vec3 painting(sampler2D atlas, ivec2 corner, vec2 q, float one, float wide, float time) {
    vec3 b = stain(atlas, corner, q * vec2(0.31, 0.23) + one * 5.0);
    vec3 fine = stain(atlas, corner, q * vec2(0.9, 1.7) + one * 3.0);
    // a brush isn't a pen
    vec2 a = q * vec2(1.3333, 1.0) + (fine.rg - 0.5) * 0.014 + (b.rg - 0.5) * 0.010;
    float soft = max(wide * 1.4, 0.006);
    int kind = int(fract(one * 31.0) * 6.0);
    float other = fract(one * 7.0);
    vec3 c = kind == 0 ? painted_hall(a, other, soft, time) : kind == 1 ? painted_sea(a, b, other, soft) : kind == 2 ? painted_hills(a, b, other, soft) : kind == 3 ? painted_person(a, b, other, soft) : kind == 4 ? painted_stairs(a, b, other, soft) : painted_chair(a, b, other, soft);
    c *= 0.80 + 0.40 * fine.b;
    // the varnish went brown, and cracked
    vec2 rim = min(q, 1.0 - q);
    c *= vec3(0.98, 0.84, 0.60) * (1.0 - 0.45 * exp(-min(rim.x * 1.33, rim.y) * 11.0));
    vec3 net = stain(atlas, corner, q * vec2(1.2, 0.9) + one * 11.0);
    float crack = smoothstep(0.012, 0.002, abs(net.r - 0.5)) + smoothstep(0.010, 0.002, abs(net.g - 0.47));
    return c * (1.0 - 0.35 * min(crack, 1.0) * (1.0 - smoothstep(0.003, 0.010, wide)));
}

// The number of a room, cut into its plate.
vec3 room_number(sampler2D atlas, ivec2 corner, vec3 brass, vec2 q, float one, float wide) {
    int number = 100 + int(one * 899.0);
    vec2 at = q * vec2(24.0, 13.6) - vec2(3.4, 1.6);
    float cut = 0.0;
    float rim = 0.0;
    for (int i = 0; i < 3; i++) {
        vec2 to = at - vec2(float(i) * 6.0, 0.0);
        if (to.x > -0.6 && to.x < 6.4) {
            cut = max(cut, dots(atlas, corner, digit(number, 2 - i), to, wide * 24.0));
            rim = max(rim, dots(atlas, corner, digit(number, 2 - i), to - vec2(0.35), wide * 24.0));
        }
    }
    return mix(brass * (1.0 + 0.5 * rim * (1.0 - cut)), vec3(0.018, 0.011, 0.006), cut * 0.92);
}

// What swings behind the glass of a tall clock, and its two weights. It's in the middle as each second starts, when it ticks.
vec3 pendulum(vec2 q, float one, float wide, float time) {
    float kind = fract(one * 53.0);
    // the same ones that stand still in clocks.glsl
    float swing = kind > 0.80 && kind <= 0.93 ? 0.004 : 0.115 * sin(3.14159265 * time);
    vec2 a = vec2(q.x - 0.5, q.y * 2.74);
    vec3 c = vec3(0.022, 0.012, 0.007) * (1.3 - 0.7 * q.y);
    for (int i = 0; i < 2; i++) {
        float x = i == 0 ? -0.27 : 0.27;
        float low = i == 0 ? 1.55 : 1.05;
        c = mix(c, vec3(0.15, 0.09, 0.03), 0.8 * line_cover(a.x - x, 0.010, wide) * step(a.y, low));
        float weight = square(a, vec2(x - 0.085, low), vec2(x + 0.085, low + 0.60), wide);
        float round_ = (a.x - x) / 0.085;
        c = mix(c, vec3(0.62, 0.38, 0.12) * (0.25 + 0.9 * exp(-pow(round_ + 0.35, 2.0) * 7.0) + 0.25 * exp(-pow(round_ - 0.6, 2.0) * 14.0)), weight);
    }
    vec2 from = vec2(0.0, -0.35);
    vec2 way = vec2(sin(swing), cos(swing));
    vec2 to = a - from;
    float along = dot(to, way);
    float off = to.x * way.y - to.y * way.x;
    c = mix(c, vec3(0.50, 0.31, 0.10), line_cover(off, 0.014, wide) * step(along, 2.45));
    vec2 bob = to - way * 2.55;
    float r = length(bob) / 0.215;
    vec3 disc = vec3(0.70, 0.43, 0.14) * (0.35 + 0.75 * smoothstep(0.9, -0.6, dot(bob, vec2(0.7, 0.75)) / 0.215)) * (r > 0.80 ? 1.25 : 1.0);
    return mix(c, disc, clamp((1.0 - r) * 0.215 / wide + 0.5, 0.0, 1.0));
}

// Coal that glows, and flames over it, as light.
vec3 burning(sampler2D atlas, ivec2 corner, vec2 q, float one, float time) {
    vec3 slow = stain(atlas, corner, q * vec2(0.35, 0.28) + vec2(one, time * 0.013));
    vec3 fast = stain(atlas, corner, q * vec2(0.42, 0.20) + vec2(one * 3.0 + time * 0.02, time * 0.34));
    float up = 1.0 - q.y;
    float flame = smoothstep(0.30, 0.75, fast.r * 0.65 + slow.g * 0.35 + 0.52 - up * 0.95);
    float coal = smoothstep(0.34, 0.0, up) * smoothstep(0.30, 0.70, slow.r + 0.15 * sin(time * 1.3 + slow.b * 9.0));
    return vec3(1.60, 0.62, 0.12) * flame * (0.5 + flame) + vec3(1.7, 0.34, 0.04) * coal + vec3(0.10, 0.018, 0.003);
}
