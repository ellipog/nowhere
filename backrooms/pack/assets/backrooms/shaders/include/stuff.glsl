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
// Where one is come out in a square hole, for a ray that goes in at `q`, from -0.5 to 0.5 across it, and `slant` along for each it goes in. It's
// `deep` as it's wide. The last is how far down that is, from 0 at the edge to 1 on the ground.
vec3 into_hole(vec2 q, vec2 slant, float deep) {
    vec2 room = (0.5 * sign(slant) - q) / mix(slant, vec2(1e-5), lessThan(abs(slant), vec2(1e-5)));
    float t = min(min(room.x, room.y), deep);
    return vec3(q + slant * t, t / deep);
}

Look glazed(sampler2D atlas, ivec2 corner, vec2 at, float wide, vec3 tone, float left, vec3 n, vec3 right, vec3 down, vec2 slant) {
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
    vec3 in_hole = into_hole(in_, slant, 0.13);
    if (broken > 0.0 && w < 0.5) {
        // the mortar is where the ray meets it, with ridges where the trowel went, and on its way there it can meet the side of the next tile
        float ridge = 0.5 + 0.5 * sin((in_hole.x + hash(tile) * 3.0) * 38.0 + 4.0 * mid.r);
        vec3 bed = vec3(0.36, 0.33, 0.27) * (0.62 + 0.40 * ridge) * (0.8 + 0.4 * mid.b);
        // darker in its corners, and the one below what the light comes from
        vec2 rim = 0.5 - abs(in_hole.xy);
        bed *= 1.0 - 0.45 * exp(-rim.x * 11.0) - 0.45 * exp(-rim.y * 11.0);
        bed *= 1.0 - 0.45 * smoothstep(0.24, 0.0, in_hole.y + 0.5) * (abs(n.y) > 0.5 ? 0.0 : 1.0);
        vec3 side = mix(tone * 0.55, vec3(0.42, 0.36, 0.27), 0.4) * (1.0 - 0.5 * in_hole.z);
        look.color = mix(look.color, in_hole.z < 0.999 ? side : bed, broken);
    } else {
        look.color = mix(look.color, vec3(0.36, 0.33, 0.27) * (0.8 + 0.4 * mid.b), broken);
    }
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
Look papered(sampler2D atlas, ivec2 corner, float u, float y, vec2 gx, vec2 gy, float plane, float strip, float left, float soaked, vec3 n, vec3 right) {
    Look look;
    vec2 at = vec2(u, -y);
    vec3 color = to_linear(surface(atlas, corner, vec2(0.0, 0.0), at, gx, gy, vec3(214.0, 190.0, 116.0), 0.03));
    vec3 bump = surface(atlas, corner, vec2(1.0, 0.0), at, gx, gy, vec3(129.0, 127.0, 140.0), 0.03) * 2.0 - 1.0;
    look.bump = 1.0 + 0.16 * bump.z;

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
    look.n = normalize(n + (right * bump.x + vec3(0.0, -bump.y, 0.0)) * 2.2);
    return look;
}

// How far gone the paint is, over 0.7 it's off.
float flaked(sampler2D atlas, ivec2 corner, vec2 at, float plane, float left) {
    float big = stain(atlas, corner, at / 12.0 + vec2(0.0, hash(vec2(plane, 4.0)))).g;
    float mid = stain(atlas, corner, at / 4.0 + vec2(0.0, hash(vec2(plane, 5.0)))).g;
    float small = stain(atlas, corner, at / 0.9 + vec2(0.0, hash(vec2(plane, 6.0)))).r;
    return big * 0.55 + mid * 0.35 + small * 0.18 + 0.10 * left;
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
    look.n = normalize(n + right * 0.020 * bump.x * low + (right * bump.x + vec3(0.0, -bump.y, 0.0)) * off * 0.9);
    if (wide < 0.02 && much > 0.62 && much < 0.76) {
        // the paint is thick, and curls up where it lets go
        const float E = 0.006;
        vec2 to = vec2(flaked(atlas, corner, at + vec2(E, 0.0), plane, left), flaked(atlas, corner, at + vec2(0.0, E), plane, left)) - much;
        float edge_ = smoothstep(0.670, 0.698, much) * (1.0 - smoothstep(0.708, 0.722, much));
        look.n = normalize(look.n + (right * to.x + vec3(0.0, -to.y, 0.0)) / E * edge_ * 1.1 * (1.0 - smoothstep(0.006, 0.02, wide)));
    }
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

// A floor of glazed tiles with clear water on some of it, and light playing on the bottom. `me` is where it is from the camera.
Look flooded(sampler2D atlas, ivec2 corner, vec2 xz, vec2 me, float wide, float left, vec3 n, vec2 slant, Now now) {
    float deep = depth_at(atlas, corner, xz, 0.80 * now.area.z);
    float pool = smoothstep(0.0, 0.02, deep);
    vec2 wave = pool > 0.0 ? waves(xz, me, now.time) * (1.0 - smoothstep(0.02, 0.10, wide)) : vec2(0.0);
    Look look = glazed(atlas, corner, xz + wave * 0.6 * pool, wide, vec3(0.46, 0.54, 0.50), left, n, vec3(1.0, 0.0, 0.0), vec3(0.0, 0.0, 1.0), slant);
    // the edge of it dries and leaves a line
    look.color = mostly(look.color, vec3(0.74, 0.68, 0.50), exp(-abs(deep + 0.04) * 60.0) * 0.6);
    if (pool > 0.0) {
        float down = 1.0 - exp(-max(deep, 0.0) * 5.0);
        look.color = mix(look.color, look.color * vec3(0.50, 0.92, 0.88), down * pool);
        look.bump = mix(look.bump, 1.0 + 0.62 * (web(xz + wave * 0.6, now.time, wide) - 0.85) * down, pool);
        look.n = mix(look.n, normalize(vec3(-wave.x, 1.0, -wave.y)), pool);
        look.gloss = mix(look.gloss, 1.0, pool);
        look.rough = mix(look.rough, 0.002, pool);
    }
    return look;
}

// Carpet, with puddles where there's water. `lean` is the way the light comes from, and `shine` how much it shines where it's damp.
Look carpeted(sampler2D atlas, ivec2 corner, vec2 xz, vec2 me, vec2 fx, vec2 fy, vec2 lean, float left, Now now, out float shine) {
    Look look;
    look.n = vec3(0.0, 1.0, 0.0);
    look.gloss = 0.0;
    look.rough = 0.1;
    vec3 mid = stain(atlas, corner, xz.yx / 6.0);
    float wet = max(now.area.y, 0.80 * now.area.z);
    float deep = wet > 0.0 ? depth_at(atlas, corner, xz, wet) : -1.0;
    float pool = smoothstep(-0.004, 0.012, deep);
    vec2 wave = pool > 0.0 ? waves(xz, me, now.time) * (1.0 - smoothstep(0.02, 0.10, max(length(fx), length(fy)))) : vec2(0.0);
    // what's on the bottom of a puddle moves with the water
    vec2 at = xz + wave * 0.35 * pool;
    look.color = to_linear(surface(atlas, corner, vec2(2.0, 0.0), at, fx, fy, vec3(155.0, 138.0, 83.0), 0.02));
    vec3 bump = surface(atlas, corner, vec2(3.0, 0.0), at, fx, fy, vec3(128.0, 127.0, 145.0), 0.02) * 2.0 - 1.0;
    look.bump = mix(1.0 + 0.24 * bump.z, 1.0, 0.6 * pool);
    look.n = normalize(vec3(bump.x * 1.6 * (1.0 - pool), 1.0, bump.y * 1.6 * (1.0 - pool)));
    vec3 big = stain(atlas, corner, xz / 20.0);
    look.color *= vec3(0.86, 0.84, 0.86) * (0.86 + 0.28 * big.r);
    look.color = mostly(look.color, vec3(0.78, 0.71, 0.58), smoothstep(0.45, 0.95, mid.g) * mix(0.20, 0.7, left));
    // where it's wet
    float soak = big.g * 0.72 + mid.r * 0.30 + 0.10 * left - 0.06;
    float damp = max(smoothstep(0.65, 0.80, soak), smoothstep(-0.35, 0.0, deep));
    look.color = mostly(look.color, vec3(0.52, 0.47, 0.40), damp * 0.62);
    shine = damp * 0.6 * (1.0 - pool);
    if (deep > -0.35) {
        // soaked, and then under water that isn't clean
        look.color = mostly(look.color, vec3(0.42, 0.37, 0.30), smoothstep(-0.30, 0.0, deep));
        look.color = mix(look.color, vec3(0.040, 0.032, 0.014), pool * (1.0 - exp(-max(deep, 0.0) * 2.4)));
        look.n = normalize(mix(look.n, vec3(-wave.x, 1.0, -wave.y), pool));
        look.gloss = pool;
        look.rough = 0.002;
    }
    return look;
}

// Ceiling tiles, some of them turned around, with how much more light they get last.
vec4 hung(sampler2D atlas, ivec2 corner, vec2 xz, vec2 fx, vec2 fy, vec2 lean, float left, Now now) {
    vec2 tile = vec2(floor(xz.x * 2.0), floor(xz.y));
    vec2 q = xz;
    vec2 turn = vec2(1.0);
    float r = hash(tile);
    if (fract(r * 7.0) < 0.5) {
        q = vec2(tile.x * 0.5 + 0.5 - (xz.x - tile.x * 0.5), tile.y + 1.0 - (xz.y - tile.y));
        turn = vec2(-1.0);
    }
    q += vec2(0.5 * floor(fract(r * 31.0) * 2.0), 0.0);
    vec2 cx = fx * turn;
    vec2 cy = fy * turn;
    vec3 color = to_linear(surface(atlas, corner, vec2(0.0, 1.0), q, cx, cy, vec3(212.0, 204.0, 171.0), 0.016));
    vec3 bump = surface(atlas, corner, vec2(1.0, 1.0), q, cx, cy, vec3(127.0, 127.0, 116.0), 0.016) * 2.0 - 1.0;
    // a tile never hangs quite straight
    vec2 hang = vec2(hash(tile + 11.0), hash(tile + 23.0)) - 0.5;
    float more = 1.0 + clamp(dot(bump.xy * turn, lean) * 0.6, -0.4, 0.4) + dot(hang, lean) * 0.10;
    vec2 from = fract(vec2(xz.x * 2.0, xz.y)) - 0.5;
    // the bars between them, a little wider far away so they don't get lost
    vec2 to_bar = vec2(0.25 - 0.5 * abs(from.x), 0.5 - abs(from.y));
    vec2 wide = max(abs(fx) + abs(fy), 0.0005);
    vec2 thick = 0.0158 + 0.22 * min(wide, 0.09);
    float metal = max(line_cover(to_bar.x, thick.x, wide.x), line_cover(to_bar.y, thick.y, wide.y));
    color *= 1.0 + 0.13 * (r - 0.6) * (1.0 - metal);
    // each tile sits back from its bars, in their shade
    vec2 back = max(to_bar - 0.0158, 0.0);
    color *= 1.0 - (0.15 * (exp(-back.x * 26.0) + exp(-back.y * 26.0))) * (1.0 - metal);
    color = mix(color, vec3(0.80, 0.75, 0.56), metal * smoothstep(0.004, 0.03, max(wide.x, wide.y)));
    vec3 big = stain(atlas, corner, xz / 15.0 + 0.3);
    vec3 mid = stain(atlas, corner, xz / 4.0);
    color = mostly(color, vec3(0.90, 0.84, 0.70), smoothstep(0.35, 0.8, big.r));
    // where water came through and dried: brown at the edge it dried from, faint inside, and once more further in.
    // There's more of that over water
    float level = big.g * 0.74 + mid.g * 0.28 + 0.16 * (hash(tile + 5.0) - 0.5) + 0.17 * left + 0.14 * now.area.y - 0.200 - 0.655;
    float wet = smoothstep(-0.012, 0.012, level);
    float rim = wet * exp(-max(level, 0.0) * 34.0);
    float again = smoothstep(0.045, 0.060, level) * exp(-max(level - 0.060, 0.0) * 40.0);
    float brown = (0.24 * wet + 0.62 * rim + 0.34 * again) * (1.0 - metal * 0.75);
    color = mostly(color, vec3(0.66, 0.47, 0.25), brown);
    color *= 1.0 - 0.10 * smoothstep(-0.10, 0.0, level) * (1.0 - wet);
    return vec4(color, more);
}

// How much of another area it takes until its own floor and walls show, where the carpet and the paper are torn. It would be `when` if
// they ended straight. `u` is how far right along a wall it is, and `plane` which wall.
float torn(sampler2D atlas, ivec2 corner, vec3 p, bool over, float u, float plane, float when, float other) {
    if (other <= 0.0) {
        return when;
    }
    // well inside, nothing of the edge is left
    float most = mix(1.0, 0.3, smoothstep(0.75, 0.99, other));
    if (other > 0.99) {
        return min(when, most);
    }
    vec2 at = over ? p.xz : vec2(u + plane * 3.7, p.y * 0.6);
    vec3 rag = stain(atlas, corner, at / 5.0);
    vec3 shred = stain(atlas, corner, at / 0.8);
    when = over ? 0.5 + 0.75 * (rag.g - 0.5) + 0.05 * (shred.g - 0.5) : mix(0.5, when, 0.6) + 0.8 * (rag.r - 0.5) + 0.35 * (rag.b - 0.5) + 0.06 * (shred.g - 0.5);
    return clamp(when, 0.04, min(most, 0.96));
}
