// What a hotel is made of: dark panels with red paper over them, a carpet with a pattern, and a ceiling pressed out of tin.

// How far inside the edge of a shape something is, as how much of a pixel `wide` across it covers.
float cover(float inside, float wide) {
    return clamp(inside / wide + 0.5, 0.0, 1.0);
}

// Dark polished wood, with its grain along the second number.
vec3 wood(sampler2D atlas, ivec2 corner, vec2 at, float seed) {
    vec3 grain = stain(atlas, corner, vec2(at.x * 1.9, at.y * 0.1125) + seed);
    vec3 fine = stain(atlas, corner, vec2(at.x * 6.0, at.y * 0.35) + seed * 3.0);
    float rings = 0.5 + 0.5 * sin(6.2831853 * (at.x * 5.0 + at.y * 0.125) + grain.r * 18.0);
    return mix(vec3(0.050, 0.018, 0.009), vec3(0.135, 0.055, 0.024), clamp(0.30 * rings + 0.75 * (fine.b - 0.25), 0.0, 1.0));
}

// One flower of the paper, about the middle of its field: over 0 is inside.
float flower(vec2 q) {
    q.x = abs(q.x);
    vec2 p = q + vec2(0.0, 0.045);
    float r = length(p);
    float a = atan(p.x, p.y);
    // a fan of petals, longest at the top, with a gap between each and the next
    float reach_ = 0.232 - 0.030 * a * a;
    float fan = min(reach_ * (0.86 + 0.14 * cos(a * 6.0)) - r, abs(sin(a * 3.0 + 1.5708)) * r * 0.62 - 0.0055);
    fan = min(min(fan, r - 0.062), (2.05 - a) * 0.2);
    // its heart
    float d = max(fan, max(0.046 - r, min(0.056 - abs(r - 0.02), 0.012 - abs(r - 0.044))));
    // scrolls to both sides under it
    vec2 s = q - vec2(0.105, -0.165);
    d = max(d, min(0.078 - length(s), length(s - vec2(0.014, 0.026)) - 0.058));
    d = max(d, 0.021 - length(s - vec2(-0.012, 0.022)));
    s = q - vec2(0.052, -0.245);
    d = max(d, min(0.050 - length(s), length(s - vec2(0.012, 0.012)) - 0.036));
    // and what hangs from it, and a bud over it
    s = q - vec2(0.0, -0.225);
    d = max(d, 0.024 - length(s * vec2(1.0, 0.36)));
    s = q - vec2(0.0, 0.262);
    return max(d, 0.026 - length(s * vec2(1.0 + s.y * 6.0, 0.62)));
}


Look papered_red(sampler2D atlas, ivec2 corner, float u, float y, vec2 gx, vec2 gy, float plane, float left, vec3 n, vec3 right) {
    Look look;
    float wide = max(length(gx) + length(gy), 0.0015);
    vec3 big = stain(atlas, corner, vec2(u, -y) / 12.0 + vec2(0.0, hash(vec2(plane, 14.0))));
    vec3 mid = stain(atlas, corner, vec2(u, -y) / 4.0 + vec2(0.0, hash(vec2(plane, 15.0))));
    vec3 down = vec3(0.0, -1.0, 0.0);
    look.bump = 1.0;
    look.n = n;
    if (y > 1.03 && y < 2.88) {
        // the pattern is half a block wide, with every other row between those of the last
        vec2 q = vec2(u * 2.0, (y - 1.03) * 1.45);
        float row = floor(q.y);
        q.x += 0.5 * mod(row, 2.0);
        vec2 at = fract(q) - 0.5;
        float w = wide * 2.0;
        float figure = flower(vec2(at.x * 0.80, at.y * 0.92));
        // stems from each to the next, which meet in between
        float stem = 0.012 - abs(abs(at.x) - 0.5 * smoothstep(0.02, 0.5, abs(at.y)) * 0.98 + 0.018 * sin(at.y * 25.0));
        stem = min(stem, abs(at.y) - 0.16);
        float gold = max(cover(figure, w), cover(stem, w) * 0.9);
        float clear = 1.0 - smoothstep(0.10, 0.45, w);
        gold = mix(0.30, gold, clear);
        vec3 weave = stain(atlas, corner, vec2(u * 5.0, y * 0.6));
        vec3 red = vec3(0.150, 0.016, 0.014) * (0.86 + 0.28 * weave.r);
        vec3 dull = vec3(0.330, 0.165, 0.062) * (0.80 + 0.40 * mid.r);
        look.color = mix(red, dull, gold);
        look.color *= 1.0 - 0.35 * clear * (cover(figure + 0.022, w) - cover(figure, w));
        // seams, and what it has been through
        float seam = min(fract(u), 1.0 - fract(u));
        look.color *= 1.0 - 0.22 * smoothstep(wide * 1.5, 0.0, seam) * min(1.0, 0.006 / wide);
        look.color = mix(look.color, vec3(dot(look.color, vec3(0.333))) * vec3(1.5, 1.05, 0.7), smoothstep(0.45, 0.80, big.r) * mix(0.15, 0.55, left));
        look.color = mostly(look.color, vec3(0.50, 0.40, 0.32), smoothstep(0.58, 0.78, mid.g * 0.5 + big.g * 0.55) * mix(0.1, 0.8, left));
        look.gloss = 0.16 * gold;
        look.rough = 0.14;
        look.bump += 0.10 * gold;
        // it's pressed into the paper from behind, so it's round at its edges
        float shows = 1.0 - smoothstep(0.02, 0.07, w);
        if (shows > 0.0 && abs(figure) < 0.035) {
            const float E = 0.004;
            float over_ = flower(vec2((at.x + E) * 0.80, at.y * 0.92)) - figure;
            float up_ = flower(vec2(at.x * 0.80, (at.y + E) * 0.92)) - figure;
            look.n = normalize(n - (right * over_ + vec3(0.0, up_, 0.0)) / E * smoothstep(0.035, 0.004, abs(figure)) * 0.85 * shows);
        }
        // and the threads of the paper
        look.n = normalize(look.n + right * (weave.r - 0.5) * 0.25 * shows);
        return look;
    }
    look.gloss = 0.42;
    look.rough = 0.05 + 0.05 * mid.g;
    if (y >= 2.88) {
        // a moulding under the ceiling
        float h = (y - 2.88) / 0.12;
        look.color = vec3(0.46, 0.38, 0.25) * (0.75 + 0.35 * mid.r);
        look.bump = 0.80 + 0.45 * sin(h * 6.6 + 0.6) * (1.0 - smoothstep(0.01, 0.05, wide));
        look.gloss = 0.1;
        return look;
    }
    // panels, each with an edge that slants in, between upright and level boards
    vec2 q = vec2(fract(u + 0.5) - 0.5, y);
    vec2 half_ = vec2(0.375, 0.315);
    vec2 to = half_ - abs(q - vec2(0.0, 0.525));
    float in_ = min(to.x, to.y);
    bool level_ = y > 0.90 || y < 0.15;
    look.color = wood(atlas, corner, level_ ? vec2(y, u) : vec2(u, y), hash(vec2(mod(floor(u + 0.5), 240.0) + (in_ > 0.0 ? 0.5 : 0.0), plane)) * 5.0);
    float soft = max(wide, 0.004);
    float slant = smoothstep(-soft, soft, in_) * (1.0 - smoothstep(0.055 - soft, 0.055 + soft, in_));
    vec3 lean = to.x < to.y ? right * -sign(q.x) : down * sign(q.y - 0.525);
    look.n = normalize(n + lean * 0.30 * slant);
    look.bump = 1.0 + 0.42 * slant * (to.x < to.y ? 0.35 * -sign(q.x) : -sign(q.y - 0.525));
    // the gap around it is dark
    look.bump *= 1.0 - 0.65 * smoothstep(soft + 0.006, 0.0, abs(in_));
    if (y > 0.93) {
        // the rail on top
        float h = (y - 0.93) / 0.10;
        look.bump = mix(0.55, 1.45, smoothstep(0.15, 0.85, h)) * (1.0 - 0.4 * smoothstep(0.92, 1.0, h));
        look.n = normalize(n + vec3(0.0, 0.7 * (h - 0.4), 0.0));
    }
    look.color = mostly(look.color, vec3(0.62, 0.55, 0.45), smoothstep(0.5, 0.0, y + 0.3 * mid.r) * 0.6);
    look.gloss *= 1.0 - 0.6 * smoothstep(0.50, 0.75, mid.g) * left;
    return look;
}

// The carpet: rings and flowers in squares, and a border `near` the walls, in blocks.
Look patterned(sampler2D atlas, ivec2 corner, vec2 xz, vec2 fx, vec2 fy, float near, vec2 lean, float left) {
    Look look;
    float wide = max(length(fx), length(fy));
    vec3 pile = to_linear(surface(atlas, corner, vec2(2.0, 0.0), xz, fx, fy, vec3(155.0, 138.0, 83.0), 0.02)) / vec3(0.329, 0.254, 0.087);
    vec3 bump = surface(atlas, corner, vec2(3.0, 0.0), xz, fx, fy, vec3(128.0, 127.0, 145.0), 0.02) * 2.0 - 1.0;
    vec3 big = stain(atlas, corner, xz / 20.0);
    vec3 mid = stain(atlas, corner, xz.yx / 6.0);
    const vec3 RED = vec3(0.150, 0.012, 0.012);
    const vec3 GOLD = vec3(0.400, 0.205, 0.045);
    const vec3 NAVY = vec3(0.012, 0.018, 0.042);
    const vec3 CREAM = vec3(0.420, 0.330, 0.190);
    vec2 q = fract(xz) - 0.5;
    vec2 a = abs(q);
    float w = max(wide, 0.012);
    float eight = max(max(a.x, a.y), (a.x + a.y) * 0.7071);
    float r = length(q);
    float round_ = atan(q.y, q.x);
    vec3 c = NAVY;
    c = mix(c, GOLD, cover(0.455 - eight, w));
    c = mix(c, RED, cover(0.425 - eight, w));
    c = mix(c, NAVY, cover(0.300 + 0.030 * cos(round_ * 8.0) - r, w));
    c = mix(c, GOLD, cover(0.225 + 0.050 * cos(round_ * 8.0) - r, w));
    c = mix(c, RED, cover(0.190 + 0.045 * cos(round_ * 8.0) - r, w));
    c = mix(c, CREAM, cover(0.085 + 0.022 * cos(round_ * 4.0) - r, w));
    c = mix(c, NAVY, cover(0.040 - r, w));
    // what's between four of them
    vec2 z = 0.5 - a;
    c = mix(c, GOLD, cover(0.175 - (z.x + z.y), w));
    c = mix(c, RED, cover(0.140 - (z.x + z.y), w));
    c = mix(c, CREAM, cover(0.050 - (z.x + z.y), w));
    // dots in the red
    vec2 d = vec2(r - 0.352, abs(fract(round_ / 6.2831853 * 16.0) - 0.5) * 0.138);
    c = mix(c, GOLD, cover(0.014 - length(d), w) * cover(0.42 - eight, w));
    // a border
    float edge = cover(0.30 - near, w);
    vec3 band = mix(RED, NAVY, cover(0.205 - near, w));
    band = mix(band, GOLD, max(cover(0.012 - abs(near - 0.29), w), cover(0.010 - abs(near - 0.205), w)));
    band = mix(band, GOLD, cover(0.030 - abs(near - 0.115) - abs(fract((xz.x + xz.y) * 4.0) - 0.5) * 0.10, w));
    c = mix(c, band, edge);
    c = mix(c, vec3(0.105, 0.040, 0.022), smoothstep(0.10, 0.45, wide));
    look.color = c * mix(vec3(dot(pile, vec3(0.333))), pile, 0.3) * (0.80 + 0.40 * big.r);
    look.bump = 1.0 - 0.30 * clamp(dot(bump.xy, lean), -1.0, 1.0) - 0.10 * bump.y + 0.26 * bump.z;
    // where people went it's worn down to grey, and some of it was wet
    float worn = smoothstep(0.48, 0.80, big.g * 0.7 + mid.g * 0.35) * mix(0.35, 0.8, left);
    look.color = mix(look.color, vec3(dot(look.color, vec3(0.45))) * vec3(1.15, 1.0, 0.8) + 0.006, worn);
    look.color = mostly(look.color, vec3(0.45, 0.38, 0.32), smoothstep(0.62, 0.78, big.b * 0.6 + mid.r * 0.4) * 0.8);
    look.n = vec3(0.0, 1.0, 0.0);
    look.gloss = 0.0;
    look.rough = 0.2;
    return look;
}

// Squares of tin, half a block across, with a flower pressed into each. `lean` is which way more light comes from.
vec4 pressed(sampler2D atlas, ivec2 corner, vec2 xz, float wide, vec2 lean, float left) {
    vec2 q = fract(xz * 2.0) - 0.5;
    vec2 a = abs(q);
    float w = max(wide * 2.0, 0.01);
    float clear = 1.0 - smoothstep(0.05, 0.25, w);
    float side = max(a.x, a.y);
    float r = length(q);
    float round_ = atan(q.y, q.x);
    // how high it is, as a slope outwards from the middle: a frame, a step in, and a rosette
    float slope = smoothstep(0.03, 0.0, abs(side - 0.455)) - smoothstep(0.035, 0.0, abs(side - 0.385));
    vec2 out_ = a.x > a.y ? vec2(sign(q.x), 0.0) : vec2(0.0, sign(q.y));
    float petal = 0.215 + 0.070 * cos(round_ * 8.0);
    float bulge = smoothstep(0.045, 0.0, abs(r - petal)) - smoothstep(0.03, 0.0, abs(r - 0.075));
    vec2 tilt = out_ * slope + q / max(r, 0.02) * bulge * 0.9;
    vec3 big = stain(atlas, corner, xz / 15.0 + 0.3);
    vec3 mid = stain(atlas, corner, xz / 4.0);
    vec3 color = vec3(0.56, 0.47, 0.32) * (0.86 + 0.24 * mid.r);
    color *= 1.0 - 0.45 * clear * smoothstep(0.018 + w * 0.5, 0.0, 0.5 - side);
    color *= 1.0 - 0.20 * clear * smoothstep(0.03, 0.0, abs(r - petal - 0.02));
    // rust, where the paint let go
    float rust = smoothstep(0.66, 0.74, big.g * 0.7 + mid.g * 0.3 + 0.08 * left);
    color = mix(color, vec3(0.150, 0.055, 0.022) * (0.7 + 0.7 * mid.b), rust);
    color = mostly(color, vec3(0.75, 0.62, 0.45), smoothstep(0.55, 0.66, big.g * 0.7 + mid.g * 0.3 + 0.08 * left) * 0.7);
    return vec4(color, 1.0 + clear * (dot(tilt, lean) * 1.3 + 0.10 * (tilt.x - tilt.y)));
}
