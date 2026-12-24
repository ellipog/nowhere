// What a cellar is made of: concrete that was cast in forms, with paint on the lower part of it.

// Hairlines that run through it.
float cracks(sampler2D atlas, ivec2 corner, vec2 at, float wide) {
    vec3 a = stain(atlas, corner, at / 10.0 + 0.61);
    vec3 b = stain(atlas, corner, at / 2.5);
    float ridge = abs(a.g + 0.22 * (b.g - 0.5) - 0.52);
    return smoothstep(0.004 + wide * 0.10, 0.001, ridge) * smoothstep(0.50, 0.62, a.r) * (1.0 - smoothstep(0.02, 0.08, wide));
}

vec3 bare(sampler2D atlas, ivec2 corner, vec2 at, float seed) {
    vec3 big = stain(atlas, corner, at / 15.0 + seed);
    vec3 mid = stain(atlas, corner, at / 3.75 + seed * 2.0);
    vec3 small = stain(atlas, corner, at / 0.75 + seed);
    vec3 c = vec3(0.315, 0.310, 0.285) * (0.70 + 0.34 * big.r + 0.22 * mid.g + 0.10 * small.r);
    return mostly(c, vec3(0.78, 0.74, 0.65), smoothstep(0.45, 0.8, mid.r) * 0.7);
}

// `at` is a wall's own place. The forms were two blocks wide and half as high as the wall, and left a line and four holes each.
// `which` is the colour of the paint, one of four.
Look formed(sampler2D atlas, ivec2 corner, float u, float y, vec2 gx, vec2 gy, float plane, int which, float left, vec3 n, vec3 right) {
    Look look;
    float wide = max(length(gx) + length(gy), 0.002);
    vec2 form = vec2(floor(u / 2.0), floor(y / 1.5));
    vec2 q = vec2(u, y) - form * vec2(2.0, 1.5);
    float one = hash(form + plane * 7.0);
    vec3 mid = stain(atlas, corner, vec2(u, -y) / 4.0 + vec2(0.0, hash(vec2(plane, 25.0))));
    vec3 small = stain(atlas, corner, vec2(u, -y) / 0.6 + vec2(0.0, hash(vec2(plane, 26.0))));
    look.color = bare(atlas, corner, vec2(u, -y), hash(vec2(plane, 24.0))) * (0.90 + 0.22 * one);
    look.bump = 1.0;
    look.n = n;
    look.gloss = 0.05;
    look.rough = 0.16;
    vec2 off = min(q, vec2(2.0, 1.5) - q);
    float line = max(line_cover(off.x, 0.005, wide), line_cover(off.y, 0.005, wide));
    look.color *= 1.0 - 0.55 * line;
    look.bump += 0.12 * (smoothstep(0.03, 0.006, off.x) + smoothstep(0.03, 0.006, off.y)) * (1.0 - line) * (1.0 - smoothstep(0.01, 0.04, wide));
    // the holes of the ties
    vec2 tie = vec2(abs(q.x - 1.0) - 0.62, abs(q.y - 0.75) - 0.42);
    float r = length(tie);
    float hole = 1.0 - smoothstep(0.018 - 0.5 * wide, 0.022 + 0.5 * wide, r);
    look.color *= 1.0 - 0.75 * hole;
    look.bump += 0.35 * smoothstep(0.014, 0.0, abs(r - 0.026)) * (tie.y < 0.0 ? 1.0 : -0.6) * (1.0 - smoothstep(0.004, 0.02, wide));
    // bubbles in the cast, seen from close by
    if (wide < 0.02) {
        vec2 spot = floor(vec2(u, y) / 0.06);
        float here = hash(spot + plane * 3.0);
        vec2 to = vec2(u, y) - (spot + 0.2 + 0.6 * vec2(hash(spot + 17.0), hash(spot + 41.0))) * 0.06;
        float size = 0.0025 + 0.008 * here * here * here;
        float pit = smoothstep(size + 0.4 * wide, size - 0.4 * wide - 0.001, length(to * vec2(1.0, 1.0 + 0.5 * here))) * step(0.72 - 0.35 * mid.r, here) * (1.0 - smoothstep(0.006, 0.02, wide));
        look.color *= 1.0 - 0.62 * pit;
        look.bump += 0.25 * pit * sign(to.y);
    }
    look.color *= 1.0 - 0.6 * cracks(atlas, corner, vec2(u + plane * 3.0, y), wide);
    // paint as high as one's hip, with a stripe over it
    float peel = smoothstep(0.62, 0.635 + wide, mid.g * 0.62 + small.g * 0.28 + 0.12 * left);
    vec3 tone = which == 0 ? vec3(0.260, 0.165, 0.022) : which == 1 ? vec3(0.030, 0.075, 0.115) : which == 2 ? vec3(0.185, 0.030, 0.018) : vec3(0.045, 0.095, 0.055);
    float low = cover(1.05 - y, wide) * (1.0 - peel);
    float band = line_cover(y - 1.14, 0.032, wide) * (1.0 - peel);
    vec3 paint = tone * (0.82 + 0.36 * mid.r);
    look.color = mix(look.color, paint, low * 0.94);
    look.color = mix(look.color, vec3(0.030), band * 0.9);
    look.gloss = mix(look.gloss, 0.38, low);
    look.rough = mix(look.rough, 0.07, low);
    // what ran down from the ceiling and out of the lines
    vec3 went = stain(atlas, corner, vec2(u / 7.5, y / 15.0 + hash(vec2(plane, 27.0))));
    float from = smoothstep(0.45, 0.70, stain(atlas, corner, vec2(u / 12.0, hash(vec2(plane, 28.0)))).g) * smoothstep(0.2, 2.7, y);
    look.color = mostly(look.color, vec3(0.50, 0.42, 0.32), smoothstep(0.42, 0.80, went.b) * from * (0.55 + 0.45 * left));
    // lime that came out and dried
    look.color = mix(look.color, vec3(0.55, 0.54, 0.49), smoothstep(0.55, 0.80, went.r) * from * 0.30);
    look.color = mostly(look.color, vec3(0.42, 0.38, 0.32), smoothstep(0.45, 0.0, y + 0.35 * mid.r - 0.08) * 0.85);
    return look;
}

// The floor was polished once. `near` is how far the walls are, in blocks.
Look poured(sampler2D atlas, ivec2 corner, vec2 xz, vec2 me, vec2 fx, vec2 fy, float near, float much, float time, float left) {
    Look look;
    float wide = max(max(length(fx), length(fy)), 0.001);
    vec3 big = stain(atlas, corner, xz / 16.0);
    vec3 mid = stain(atlas, corner, xz.yx / 5.0);
    vec3 small = stain(atlas, corner, xz / 0.5);
    look.color = bare(atlas, corner, xz, 0.27) * 0.72 * (0.90 + 0.2 * small.g * (1.0 - smoothstep(0.01, 0.05, wide)));
    look.bump = 1.0;
    look.n = vec3(0.0, 1.0, 0.0);
    // it was sawn into squares so it wouldn't crack, and did anyway
    vec2 off = 2.0 - abs(mod(xz, 4.0) - 2.0);
    look.color *= 1.0 - 0.6 * max(line_cover(off.x, 0.004, wide), line_cover(off.y, 0.004, wide));
    look.color *= 1.0 - 0.7 * cracks(atlas, corner, xz.yx, wide);
    // a line to walk behind, along the walls
    float worn = smoothstep(0.46, 0.62, small.r * 0.4 + mid.g * 0.6 + 0.1 * left);
    look.color = mix(look.color, vec3(0.360, 0.225, 0.025) * (0.8 + 0.3 * mid.r), line_cover(near - 0.42, 0.045, wide) * (1.0 - 0.85 * worn));
    // oil
    float spot = mid.g * 0.72 + small.g * 0.10 + big.r * 0.22;
    float oil = smoothstep(0.62, 0.70, spot);
    look.color = mostly(look.color, vec3(0.60, 0.57, 0.50), smoothstep(0.50, 0.64, spot) * 0.7);
    look.color = mix(look.color, vec3(0.035, 0.032, 0.028), oil * 0.72);
    look.gloss = mix(0.30, 0.65, max(oil, smoothstep(0.55, 0.35, big.g)));
    look.rough = mix(0.085, 0.035, oil);
    float deep = depth_at(atlas, corner, xz, 0.62 * much);
    look.color *= 1.0 - 0.45 * smoothstep(-0.25, 0.0, deep);
    if (deep > 0.0) {
        float pool = smoothstep(0.0, 0.015, deep);
        vec2 wave = waves(xz, me, time) * (1.0 - smoothstep(0.02, 0.10, wide));
        look.color = mix(look.color, look.color * vec3(0.55, 0.60, 0.55), pool);
        look.n = mix(look.n, normalize(vec3(-wave.x, 1.0, -wave.y)), pool);
        look.gloss = mix(look.gloss, 1.0, pool);
        look.rough = mix(look.rough, 0.002, pool);
    }
    return look;
}

// The slab overhead still shows the boards it was cast on.
vec4 slab(sampler2D atlas, ivec2 corner, vec2 xz, float wide, vec2 lean, float left) {
    float board = floor(xz.x * 5.0);
    float at = fract(xz.x * 5.0);
    float one = hash(vec2(mod(board, 1200.0), mod(floor((xz.y + 3.0 * hash(vec2(mod(board, 1200.0), 5.0))) / 3.0), 80.0)));
    vec3 c = bare(atlas, corner, xz.yx, 0.53) * (0.84 + 0.24 * one);
    vec3 grain = stain(atlas, corner, vec2(xz.x * 2.4, xz.y * 0.15) + one);
    float clear = 1.0 - smoothstep(0.02, 0.10, wide);
    c *= 1.0 + 0.26 * (grain.b - 0.5) * clear;
    c *= 1.0 - 0.40 * line_cover(min(at, 1.0 - at) * 0.2, 0.0035, max(wide, 0.001));
    vec3 big = stain(atlas, corner, xz / 15.0 + 0.3);
    vec3 mid = stain(atlas, corner, xz / 4.0);
    float level = big.g * 0.72 + mid.g * 0.30 + 0.14 * left - 0.72;
    c = mostly(c, vec3(0.52, 0.42, 0.30), smoothstep(-0.02, 0.05, level) * 0.6 + exp(-abs(level) * 60.0) * 0.4);
    c = mix(c, vec3(0.56, 0.55, 0.50), smoothstep(0.02, 0.0, abs(level - 0.05)) * 0.35);
    return vec4(c, 1.0 + 0.5 * (one - 0.5) * clear * clamp(lean.x, -0.5, 0.5));
}
