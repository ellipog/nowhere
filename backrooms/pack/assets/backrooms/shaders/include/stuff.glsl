// What the level is made of: paper, carpet and ceiling tiles, and in some areas glazed tiles, paint, vinyl and water.

// Water on glazed tiles or on carpet, and how the light falls on it.
struct Look {
    vec3 color;
    // How much more or less light it gets, from its own bumps.
    float bump;
    // Which way it faces.
    vec3 n;
    // How much it shines, from 0 to 1, and how blurred that is.
    float gloss;
    float rough;
};

vec3 mostly(vec3 a, vec3 b, float much) {
    return a * mix(vec3(1.0), b, much);
}

// Glazed tiles, 8 of them to a block, with dirt between them. `at` is right and down along the surface.
Look glazed(sampler2D atlas, ivec2 corner, vec2 at, float wide, vec3 tone, float left, vec3 n, vec3 right, vec3 down) {
    Look look;
    vec2 q = at * 8.0;
    vec2 tile = mod(floor(q), 1920.0);
    vec2 in_ = fract(q) - 0.5;
    vec2 off = 0.5 - abs(in_);
    float w = max(wide * 8.0, 0.01);
    float joint = max(line_cover(off.x, 0.028, w), line_cover(off.y, 0.028, w));
    // from far off each is as bright as the rest
    float clear = 1.0 - smoothstep(0.35, 1.4, w);
    float r = hash(tile);
    vec3 big = stain(atlas, corner, at / 12.0 + 0.13);
    vec3 mid = stain(atlas, corner, at / 3.0);
    look.color = tone * (1.0 + (r * 0.20 - 0.10) * clear);
    // some have cracks, and some have come off
    float weak = smoothstep(0.58, 0.80, stain(atlas, corner, (floor(q) + 0.5) / 28.0).b);
    float broken = step(0.998 - (0.004 + 0.45 * weak) * left, hash(tile + 31.0)) * clear;
    look.color = mix(look.color, vec3(0.36, 0.33, 0.27) * (0.8 + 0.4 * mid.b), broken);
    vec3 dirt = mix(vec3(0.40, 0.39, 0.31), vec3(0.17, 0.15, 0.10), smoothstep(0.35, 0.75, big.g) * (0.5 + 0.5 * left));
    look.color = mix(look.color, dirt, joint);
    // and a film of what was in the water
    look.color = mostly(look.color, vec3(0.70, 0.68, 0.50), smoothstep(0.38, 0.75, big.r) * mix(0.55, 1.0, left));
    vec2 lean = (vec2(hash(tile + 3.0), hash(tile + 17.0)) - 0.5) * 0.030 * clear;
    // their edges are round
    lean += sign(in_) * smoothstep(0.10, 0.02, off) * 0.22 * clear * (1.0 - joint);
    look.n = normalize(n + right * lean.x + down * lean.y);
    look.bump = 1.0 - 0.25 * joint - 0.30 * broken;
    look.gloss = (1.0 - joint) * (1.0 - broken) * (0.95 - 0.35 * smoothstep(0.45, 0.8, mid.g));
    look.rough = 0.006 + 0.03 * smoothstep(0.4, 0.8, mid.g) + (1.0 - clear) * 0.03;
    return look;
}

// Wallpaper. `plane` is which wall it is, `u` how far right along it and `wide` how much of it is in a pixel.
Look papered(sampler2D atlas, ivec2 corner, float u, float y, vec2 gx, vec2 gy, float plane, float strip, float left, float soaked, vec3 n) {
    Look look;
    vec2 at = vec2(u, -y);
    vec3 color = to_linear(surface(atlas, corner, vec2(0.0, 0.0), at, gx, gy, vec3(214.0, 190.0, 116.0), 0.03));
    vec3 bump = surface(atlas, corner, vec2(1.0, 0.0), at, gx, gy, vec3(129.0, 127.0, 140.0), 0.03) * 2.0 - 1.0;
    look.bump = 1.0 - 0.38 * bump.y;

    // no two walls are stained alike
    vec3 big = stain(atlas, corner, at / vec2(12.0) + vec2(0.0, hash(vec2(plane, 1.0))));
    vec3 mid = stain(atlas, corner, at / vec2(5.0) + vec2(0.0, hash(vec2(plane, 2.0))));
    vec3 run = stain(atlas, corner, vec2(u / 6.0, -y / 9.0) + vec2(0.0, hash(vec2(plane, 3.0))));

    // each length of paper is its own, and there's a seam between two
    float seam = min(fract(u), 1.0 - fract(u));
    float wide = max(length(vec2(gx.x, gy.x)), 0.004);
    color *= 1.0 + 0.055 * (hash(vec2(strip, plane)) - 0.5);
    color *= 1.0 - 0.16 * smoothstep(wide * 1.5, 0.0, seam) * min(1.0, 0.006 / wide);

    color = mix(vec3(dot(color, vec3(0.299, 0.587, 0.114))), color, 0.92);
    color = mostly(color, vec3(0.80, 0.71, 0.52), smoothstep(0.42, 0.85, big.r) * mix(0.18, 0.75, left));
    color = mostly(color, vec3(0.76, 0.64, 0.44), smoothstep(0.60, 0.80, mid.g * 0.55 + big.g * 0.55) * mix(0.02, 0.55, left));
    // damp that ran down from the ceiling
    float reach = 2.0 * smoothstep(0.50, 0.80, big.r) * left + 0.05;
    float wet = smoothstep(0.52, 0.86, run.b) * smoothstep(reach, 0.0, TOP - y) * smoothstep(0.42, 0.62, big.g);
    color = mostly(color, vec3(0.62, 0.50, 0.33), wet * mix(0.0, 0.8, left));
    // dirt over the skirting
    float dirt = smoothstep(0.75, 0.0, y + 0.5 * mid.r - 0.15) * (0.35 + 0.65 * mid.g);
    color = mostly(color, vec3(0.64, 0.55, 0.40), dirt * mix(0.45, 0.9, left));
    look.gloss = 0.0;
    look.rough = 0.2;
    if (soaked > 0.0) {
        // water that the paper drew up from the floor, with lines where it stood before
        float high = soaked * (0.35 + 1.0 * big.g + 0.25 * mid.r) - y;
        float damp = smoothstep(-0.02, 0.05, high);
        float line = exp(-abs(high) * 45.0) + 0.6 * exp(-abs(high - 0.14 - 0.1 * mid.g) * 60.0);
        color = mostly(color, vec3(0.50, 0.41, 0.27), damp);
        color = mostly(color, vec3(0.50, 0.36, 0.18), min(line, 1.0) * 0.8 * soaked);
        // and what grows in it
        float mould = smoothstep(0.60, 0.72, mid.g * 0.5 + run.r * 0.4 + 0.25 * damp - 0.12) * damp;
        color = mix(color, vec3(0.045, 0.050, 0.030), mould * 0.75);
    }
    look.color = color;
    look.n = n;
    return look;
}

// Paint, as in a hospital: shiny and green as high as one's chest and dull over that. It comes off in flakes.
Look painted(sampler2D atlas, ivec2 corner, float u, float y, vec2 gx, vec2 gy, float plane, float left, vec3 n, vec3 right) {
    Look look;
    vec2 at = vec2(u, -y);
    float wide = max(length(gx) + length(gy), 0.002);
    vec3 bump = surface(atlas, corner, vec2(1.0, 1.0), at * 0.7, gx * 0.7, gy * 0.7, vec3(127.0, 127.0, 116.0), 0.016) * 2.0 - 1.0;
    vec3 big = stain(atlas, corner, at / 12.0 + vec2(0.0, hash(vec2(plane, 4.0))));
    vec3 mid = stain(atlas, corner, at / 4.0 + vec2(0.0, hash(vec2(plane, 5.0))));
    vec3 small = stain(atlas, corner, at / 0.9 + vec2(0.0, hash(vec2(plane, 6.0))));
    float low = 1.0 - smoothstep(-0.5 * wide, 0.5 * wide, y - 1.25);
    float band = line_cover(y - 1.265, 0.018, wide);
    vec3 green = vec3(0.150, 0.265, 0.185) * (0.92 + 0.16 * mid.r);
    vec3 white = vec3(0.610, 0.600, 0.490) * (0.94 + 0.12 * mid.r);
    white = mostly(white, vec3(0.80, 0.72, 0.52), smoothstep(0.42, 0.82, big.r) * mix(0.3, 0.9, left));
    // where beds and trolleys went along it
    float scuff = smoothstep(0.56, 0.70, stain(atlas, corner, vec2(u / 8.0, y * 1.3 + hash(vec2(plane, 7.0)))).b) * exp(-pow((y - 0.82) / 0.16, 2.0));
    green = mix(green, vec3(0.10, 0.11, 0.09), scuff * 0.55);
    vec3 color = mix(white, green, low);
    color = mix(color, vec3(0.055, 0.085, 0.065), band);
    // what's under it, where it came off. The edges throw a little shade
    float much = big.g * 0.55 + mid.g * 0.35 + small.r * 0.18 + 0.10 * left;
    float off = smoothstep(0.700, 0.706 + wide, much);
    float edge = smoothstep(0.670, 0.700, much) * (1.0 - off);
    color = mix(color, vec3(0.47, 0.44, 0.36) * (0.75 + 0.5 * small.g), off);
    color *= 1.0 - 0.25 * edge * (1.0 - smoothstep(0.01, 0.04, wide));
    // and what ran down
    float run = smoothstep(0.55, 0.85, stain(atlas, corner, vec2(u / 5.0, y / 11.0 + hash(vec2(plane, 8.0)))).b) * smoothstep(0.42, 0.62, big.g);
    color = mostly(color, vec3(0.58, 0.44, 0.26), run * (0.22 + 0.33 * left) * (1.0 - 0.4 * off));
    float dirt = smoothstep(0.55, 0.0, y + 0.4 * mid.r - 0.12);
    color = mostly(color, vec3(0.55, 0.50, 0.38), dirt * 0.8);
    look.color = color;
    look.bump = 1.0 - 0.10 * bump.y * (1.0 - 0.5 * low);
    look.n = normalize(n + right * 0.020 * bump.x * low);
    look.gloss = 0.75 * low * (1.0 - off) * (1.0 - 0.6 * scuff);
    look.rough = 0.05 + 0.05 * mid.g;
    return look;
}

// Squares of vinyl, light and dark, half a block across. They were polished once.
Look vinyl(sampler2D atlas, ivec2 corner, vec2 xz, vec2 gx, vec2 gy, float left) {
    Look look;
    vec2 q = xz * 2.0;
    vec2 tile = mod(floor(q), 480.0);
    float wide = max(max(abs(gx.x) + abs(gy.x), abs(gx.y) + abs(gy.y)), 0.0005);
    vec2 off = (0.5 - abs(fract(q) - 0.5)) * 0.5;
    float joint = max(line_cover(off.x, 0.0022, wide), line_cover(off.y, 0.0022, wide));
    // a pixel that has some of both is in between
    vec2 to_edge = clamp(off / wide + 0.5, 0.5, 1.0);
    float sure = (to_edge.x * 2.0 - 1.0) * (to_edge.y * 2.0 - 1.0);
    float odd = mod(tile.x + tile.y, 2.0);
    odd = mix(0.5, odd, sure);
    vec3 big = stain(atlas, corner, xz / 15.0);
    vec3 mid = stain(atlas, corner, xz.yx / 4.0);
    vec3 small = stain(atlas, corner, xz / 0.6 + hash(tile));
    float clear = 1.0 - smoothstep(0.006, 0.03, wide);
    vec3 color = mix(vec3(0.42, 0.44, 0.35), vec3(0.105, 0.165, 0.125), odd);
    // flecks in it
    color *= 1.0 + 0.30 * (smoothstep(0.56, 0.72, small.b) - smoothstep(0.56, 0.72, small.g)) * clear;
    color *= 1.0 + 0.10 * (hash(tile + 9.0) - 0.5);
    color = mix(color, vec3(0.045, 0.042, 0.030), joint);
    // the way people went is worn, and the rest has old polish on it
    float worn = smoothstep(0.35, 0.75, big.g * 0.7 + mid.g * 0.35);
    color = mix(color, mix(vec3(dot(color, vec3(0.333))), vec3(0.27, 0.25, 0.18), 0.5), worn * 0.40);
    color = mostly(color, vec3(0.62, 0.54, 0.38), smoothstep(0.45, 0.85, big.r) * mix(0.3, 0.9, left));
    look.color = color;
    look.bump = 1.0;
    vec2 lean = (vec2(hash(tile + 3.0), hash(tile + 17.0)) - 0.5) * 0.010;
    look.n = normalize(vec3(lean.x, 1.0, lean.y));
    look.gloss = mix(0.80, 0.28, worn) * (1.0 - 0.5 * joint);
    look.rough = mix(0.015, 0.09, worn);
    return look;
}

// How deep water stands on the floor, in no particular unit: over 0 there's some, and just under it's wet.
float depth_at(sampler2D atlas, ivec2 corner, vec2 xz, float much) {
    vec3 big = stain(atlas, corner, xz / 20.0 + 0.41);
    vec3 mid = stain(atlas, corner, xz.yx / 6.0);
    return much * 1.12 - 0.92 + (big.g - 0.5) * 1.5 + (mid.r - 0.5) * 0.35;
}

// The light that water gathers in a web of lines on what's under it, from 0 to about 3. It moves. `far` softens it.
float web(vec2 xz, float time, float far) {
    float sum = 0.0;
    for (int k = 0; k < 2; k++) {
        vec2 q = (k == 0 ? xz : xz.yx * 1.37 + 5.0) * 6.2831853 * vec2(0.95, 0.90);
        for (int i = 0; i < 3; i++) {
            float s = 1.0 + 0.6 * float(i);
            q += vec2(sin(q.y * 0.83 * s + time * (0.9 - 0.25 * float(i))), cos(q.x * 0.91 * s - time * (0.7 + 0.2 * float(i)))) * 0.95 / s;
        }
        float line = 1.0 - 0.5 * abs(sin(q.x) + sin(q.y));
        line *= line;
        sum += line * line * mix(line, 0.6, 0.4);
    }
    return mix(1.65 * sum, 1.0, clamp(far * 14.0, 0.0, 1.0));
}

// How the surface of the water leans: slow waves, rings where drops come down, and those around whoever wades through it. `me`
// is where it is from the camera.
vec2 waves(vec2 xz, vec2 me, float time) {
    const float ROUND = 6.2831853 / 240.0;
    vec2 a = vec2(37.0, 61.0) * ROUND;
    vec2 b = vec2(-73.0, 41.0) * ROUND;
    vec2 c = vec2(118.0, -87.0) * ROUND;
    vec2 lean = a * 0.0030 * cos(dot(xz, a) + time * 0.9) + b * 0.0022 * cos(dot(xz, b) - time * 1.1) + c * 0.0016 * cos(dot(xz, c) + time * 1.7);
    vec2 d = vec2(-191.0, -223.0) * ROUND;
    lean += d * 0.0008 * cos(dot(xz, d) + time * 2.6);
    vec2 e = vec2(313.0, -152.0) * ROUND;
    lean += e * 0.0005 * cos(dot(xz, e) - time * 3.3);
    // nobody stands quite still
    float off = length(me);
    lean += me / max(off, 0.05) * 0.050 * exp(-off * 0.9) * smoothstep(0.10, 0.35, off) * cos(off * 15.0 - time * 5.5) * (0.65 + 0.35 * sin(time * 0.8));
    vec2 q = xz / 2.0;
    vec2 cell = floor(q);
    for (int k = -1; k <= 1; k++) {
        for (int i = -1; i <= 1; i++) {
            vec2 s = cell + vec2(float(i), float(k));
            vec2 name = mod(s, 120.0);
            float each = 2.6 + 5.0 * hash(name + 41.0);
            float beat = time / each + hash(name + 47.0);
            // only some places drip
            if (hash(name + 53.0) > 0.45) {
                continue;
            }
            float age = fract(beat) * each;
            vec2 from = (q - s - 0.2 - 0.6 * vec2(hash(name + 59.0), hash(name + 61.0))) * 2.0;
            float far = length(from);
            float ring = far - age * 0.55;
            float much = exp(-age * 1.1) * exp(-ring * ring * 60.0) * smoothstep(2.0, 1.2, far);
            lean += from / max(far, 0.02) * 0.16 * much * cos(ring * 48.0);
        }
    }
    return lean;
}
