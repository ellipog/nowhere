// Draws the Backrooms: textures laid out in the world rather than by block, light worked out in advance, and stains.
//
// Everything comes from one texture of 3072 by 3584 in the block atlas. The first eight squares of 512 are:
//
//   wallpaper      its bumps      carpet        its bumps
//   ceiling tiles  their bumps    small parts   noise
//
// Under them is the walls' light, and to the right the floor's, the ceiling's and the plan, for all the pieces the level is
// made of. The photographs on the furniture are under those. How lit each corner of the furniture is comes with its model.

#include <backrooms:pieces.glsl>

const vec2 WHOLE = vec2(3072.0, 3584.0);
const vec2 FLOOR_LIGHT = vec2(2064.0, 16.0);
const vec2 CEILING_LIGHT = vec2(2064.0, 1776.0);
const ivec2 PLAN = ivec2(2480, 1776);
const float TOP = 3.0;
// Where the furniture's pictures are, the same as in tools/patches.calx: all below the last, what's below the third in the
// left two thirds, and to the right first what shines and then what gives light.
const vec2 SHINY = vec2(2464.0, 2000.0);
const float LIT = 2264.0;
const float THINGS = 2432.0;
const float MORE_THINGS = 2688.0;

// The corner of our texture in the atlas, in pixels. The biggest sprite comes first, after an edge whose width depends on
// the player's mipmap and anisotropy settings.
bool find_level(sampler2D atlas, vec2 uv, out ivec2 corner) {
    for (int i = 0; i < 9; i++) {
        int p = 1 << (i + 4) % 9;
        ivec3 a = ivec3(texelFetch(atlas, ivec2(p, p), 0).rgb * 255.0 + 0.5);
        ivec3 b = ivec3(texelFetch(atlas, ivec2(p + 1, p), 0).rgb * 255.0 + 0.5);
        if (a == ivec3(11, 87, 199) && b == ivec3(203, 5, 61)) {
            corner = ivec2(p);
            vec2 at = uv * vec2(textureSize(atlas, 0)) - vec2(corner);
            return all(greaterThan(at, vec2(-0.5))) && all(lessThan(at, WHOLE + 0.5));
        }
    }
    corner = ivec2(0);
    return false;
}

float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

vec3 to_linear(vec3 c) {
    return c * c * (c * 0.305306011 + 0.682171111) + c * 0.012522878;
}

vec3 to_srgb(vec3 c) {
    return max(1.055 * pow(max(c, 0.0), vec3(1.0 / 2.4)) - 0.055, 0.0);
}

// A surface that repeats each block. Seen at a slant it takes several samples along the way it's squeezed.
// Too far off for that, it's all its middle colour, which is `mean`.
vec3 surface(sampler2D atlas, ivec2 corner, vec2 part, vec2 at, vec2 gx, vec2 gy, vec3 mean, float fine) {
    vec2 size = vec2(textureSize(atlas, 0));
    float lx = dot(gx, gx);
    float ly = dot(gy, gy);
    vec2 far = lx > ly ? gx : gy;
    vec2 near = lx > ly ? gy : gx;
    float long_ = max(sqrt(max(lx, ly)), 1e-6);
    float short_ = max(sqrt(min(lx, ly)), long_ / 14.0);
    int n = int(clamp(ceil(long_ / short_), 1.0, 14.0));
    vec2 step_ = far / float(n);
    float each = max(long_ / float(n), short_);
    vec2 dx = normalize(far + 1e-9) * each * 480.0 / size;
    vec2 dy = vec2(-dx.y, dx.x);
    vec4 sum = vec4(0.0);
    for (int i = 0; i < n; i++) {
        vec2 q = at + step_ * (float(i) - 0.5 * float(n - 1));
        vec2 uv = (vec2(corner) + part * 512.0 + 16.0 + fract(q) * 480.0) / size;
        sum += textureGrad(atlas, uv, dx, dy);
    }
    return mix(sum.rgb / float(n), mean / 255.0, smoothstep(fine, fine * 4.5, each));
}

// How much of a pixel `wide` across a line covers, `off` away from its middle.
float line_cover(float off, float half_, float wide) {
    return clamp((min(off + 0.5 * wide, half_) - max(off - 0.5 * wide, -half_)) / wide, 0.0, 1.0);
}

// Noise that repeats when `at` goes up by 1.
vec3 stain(sampler2D atlas, ivec2 corner, vec2 at) {
    vec2 q = clamp(fract(at) * 512.0, 1.0, 511.0);
    return textureLod(atlas, (vec2(corner) + vec2(1536.0, 512.0) + q) / vec2(textureSize(atlas, 0)), 0.0).rgb;
}

// Four blended samples that together weigh the 16 nearest pixels, so the light has no visible steps.
vec3 smooth_light(sampler2D atlas, vec2 at) {
    vec2 size = vec2(textureSize(atlas, 0));
    vec2 i = floor(at - 0.5);
    vec2 f = at - 0.5 - i;
    vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0;
    vec2 w1 = (4.0 - 6.0 * f * f + 3.0 * f * f * f) / 6.0;
    vec2 w3 = f * f * f / 6.0;
    vec2 w2 = 1.0 - w0 - w1 - w3;
    vec2 a = w0 + w1;
    vec2 b = w2 + w3;
    vec2 p = (i + w1 / a - 0.5) / size;
    vec2 q = (i + 1.5 + w3 / b) / size;
    return textureLod(atlas, vec2(p.x, p.y), 0.0).rgb * a.x * a.y
         + textureLod(atlas, vec2(q.x, p.y), 0.0).rgb * b.x * a.y
         + textureLod(atlas, vec2(p.x, q.y), 0.0).rgb * a.x * b.y
         + textureLod(atlas, vec2(q.x, q.y), 0.0).rgb * b.x * b.y;
}

// How far on the bad lamps are, from 0 to 1. `time` is in seconds.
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

vec3 unpack_light(vec3 t, float bad) {
    float much = 14.0 * (t.r * t.r * t.r + t.b * t.b * t.b * bad);
    // a little more between light and shade than there'd be
    much *= pow(clamp(much / 0.60, 0.48, 1.8), 0.42);
    // eyes, and cameras, get used to yellow light in part
    float blue = 0.92 - 0.56 * t.g;
    return much * vec3(1.0, 0.965 - (0.92 - blue) * 0.26, blue);
}

// What's in a block of the sheet: the light tile of the wall to one side of it in red and green, and in blue its lamp, whether
// it's a wall, and what can be there.
ivec3 plan(sampler2D atlas, ivec2 corner, ivec2 cell, int side) {
    ivec2 c = (cell + SHEET * 4) % SHEET;
    return ivec3(texelFetch(atlas, corner + PLAN + ivec2(c.x * 4 + side, c.y), 0).rgb * 255.0 + 0.5);
}

bool is_wall(sampler2D atlas, ivec2 corner, ivec2 cell) {
    return (plan(atlas, corner, cell, 0).b & 16) != 0;
}

// The floor's light or the ceiling's, at a place on the sheet.
vec3 flat_light(sampler2D atlas, ivec2 corner, vec2 xz, bool ceiling, float bad) {
    vec2 on = mod(xz, vec2(SHEET));
    vec2 at = vec2(corner) + (ceiling ? CEILING_LIGHT + on * 4.0 : FLOOR_LIGHT + on * 8.0);
    return unpack_light(smooth_light(atlas, at), bad);
}

// The furniture's light. `much` is how much its corners get, from 0 to 1 where nothing is in the way, and `n` is where it faces.
vec3 furniture_light(sampler2D atlas, ivec2 corner, vec2 on, vec3 p, vec3 n, float much, float bad) {
    vec2 at = on + n.xz * 0.15;
    vec3 low = flat_light(atlas, corner, at, false, bad);
    // more of it comes from where there are lamps
    float e = 0.5;
    vec2 lean = vec2(flat_light(atlas, corner, at + vec2(e, 0.0), false, bad).r - flat_light(atlas, corner, at - vec2(e, 0.0), false, bad).r,
                     flat_light(atlas, corner, at + vec2(0.0, e), false, bad).r - flat_light(atlas, corner, at - vec2(0.0, e), false, bad).r);
    float toward = clamp(dot(n.xz, lean) / max(low.r, 0.05) * 0.8, -0.35, 0.5);
    // and what's high up is nearer to them
    float high = clamp(p.y / TOP, 0.0, 1.0);
    return low * much * (1.0 + toward) * (1.0 + 0.30 * high * max(n.y + 0.4, 0.0));
}

// What glass and metal show of the room: the ceiling and its lamps, a little blurred.
vec3 mirrored(sampler2D atlas, ivec2 corner, vec3 p, ivec2 base, vec3 r, float bad) {
    if (r.y < 0.02) {
        vec2 there = p.xz + r.xz * min(-p.y / min(r.y, -0.05), 5.0);
        return 0.12 * flat_light(atlas, corner, there + vec2(to_sheet(base + ivec2(floor(there))) + base), false, bad);
    }
    float up = (TOP - p.y) / r.y;
    vec2 there = p.xz + r.xz * min(up, 12.0);
    ivec2 cell = ivec2(floor(there));
    ivec2 to = to_sheet(base + cell) + base;
    vec3 seen = 0.5 * flat_light(atlas, corner, there + vec2(to), true, bad);
    int lamp = plan(atlas, corner, cell + to, 0).b & 15;
    vec2 q = there - vec2(cell);
    float soft = 0.03 + 0.03 * up;
    float glass = smoothstep(-soft, soft, min(q.x, 0.5 - q.x)) * smoothstep(-soft, soft, min(q.y, 1.0 - q.y));
    return seen + glass * exp(-up * 0.12) * (lamp == 1 ? 1.0 : lamp == 2 ? bad : 0.0) * vec3(7.0, 6.7, 5.2);
}

// How far a place is outside a rectangle, or 0 in it.
float beyond(vec2 at, vec2 low, vec2 high) {
    return length(max(max(low - at, at - high), 0.0));
}

// How much shade is under and around what stands in a block, by its number in the plan. `at` is from the block's corner.
float shade_of(int thing, vec2 at) {
    int kind = thing & 7;
    int more = thing >> 3 & 3;
    float far;
    if ((thing & 32) != 0) {
        // a partition, which goes from the middle to some of the sides
        far = beyond(at, vec2(0.5), vec2(0.5));
        if ((thing & 1) != 0) far = min(far, beyond(at, vec2(0.5, 0.0), vec2(0.5)));
        if ((thing & 2) != 0) far = min(far, beyond(at, vec2(0.5), vec2(1.0, 0.5)));
        if ((thing & 4) != 0) far = min(far, beyond(at, vec2(0.5), vec2(0.5, 1.0)));
        if ((thing & 8) != 0) far = min(far, beyond(at, vec2(0.0, 0.5), vec2(0.5)));
        far = max(far - 0.05, 0.0);
    } else if (kind == 1 || kind == 2 || kind == 6 || thing >= 64) {
        // its back to a wall, this deep, and `more` is where it faces. A cooler is only half as wide as its block
        float deep = kind == 1 ? 0.69 : kind == 2 ? 0.80 : 0.50;
        float side = thing >= 64 ? 0.28 : 0.03;
        vec2 low = more == 0 ? vec2(side, 1.0 - deep) : more == 3 ? vec2(1.0 - deep, side) : more == 1 ? vec2(0.02, side) : vec2(side, 0.02);
        vec2 high = more == 1 ? vec2(deep, 1.0 - side) : more == 2 ? vec2(1.0 - side, deep) : more == 0 ? vec2(1.0 - side, 0.98) : vec2(0.98, 1.0 - side);
        far = beyond(at, low, high);
    } else if (kind == 3) {
        // a pot, a bin or a bucket
        far = max(length(at - 0.5) - 0.16, 0.0);
    } else if (kind == 4) {
        return 0.52 * exp(-beyond(at, vec2(0.02), vec2(0.98)) * 6.0);
    } else if (kind == 5) {
        // one box, or a stack of them
        far = more == 0 ? beyond(at, vec2(0.15, 0.21), vec2(0.85, 0.79)) : beyond(at, vec2(0.07), vec2(0.89));
    } else if (kind == 7) {
        // a chair, that has legs
        return 0.50 * smoothstep(0.55, 0.10, length(at - 0.5));
    } else {
        return 0.0;
    }
    return 0.50 * exp(-far * 6.0) + 0.30 * exp(-far * 28.0);
}

// The picture's curve, which the camcorder undoes to get the light back.
const float EXPOSURE = 1.45;

vec3 expose(vec3 c) {
    return to_srgb(1.0 - exp(-c * EXPOSURE));
}

// A lit lamp is the only thing whose red is all the way up, which is how the camcorder knows it.

// `p` is the place, from the block `base` on the carpet; `eye` the same place from the camera.
// `lit` is how much light a corner of furniture gets. `px` and `py` are how `eye` changes a pixel over and a pixel up, `tx` and `ty` how `texcoord` does. They have to be taken
// before anything branches, or they're nonsense along the edges of blocks.
vec3 draw_level(sampler2D atlas, ivec2 corner, vec2 texcoord, vec3 p, ivec2 base, vec3 eye, float lit, vec3 px, vec3 py, vec2 tx, vec2 ty, float time) {
    vec3 lamp_color = vec3(0.0);
    float lamp_on = 0.0;

    vec3 n = cross(px, py);
    vec3 facing = normalize(n + 1e-12) * (dot(n, eye) > 0.0 ? -1.0 : 1.0);
    vec3 an = abs(n);
    n = an.x > an.y && an.x > an.z ? vec3(1.0, 0.0, 0.0) : an.y > an.z ? vec3(0.0, 1.0, 0.0) : vec3(0.0, 0.0, 1.0);
    n *= dot(n, eye) > 0.0 ? -1.0 : 1.0;

    float bad = flicker(time);
    vec2 texel = texcoord * vec2(textureSize(atlas, 0)) - vec2(corner);
    ivec2 part = ivec2(floor(texel / 512.0));
    vec3 out_ = p + n * 0.012;
    ivec2 cell = ivec2(floor(out_.xz));
    vec2 inside = out_.xz - vec2(cell);
    float dist = length(eye);
    // to where this piece is on the sheet; what's just outside a piece is the same there as in the world
    ivec2 to = to_sheet(base + cell) + base;
    ivec2 spot = cell + to;
    vec2 on = p.xz + vec2(to);

    // ---- light

    bool furniture = texel.y > MORE_THINGS || texel.x < 2048.0 && texel.y > THINGS || all(greaterThan(texel, SHINY));
    vec3 light;
    bool under = n.y < -0.5;
    bool over = n.y > 0.5;
    vec2 lean = vec2(0.0);
    float corner_dark = 1.0;
    if (furniture) {
        light = furniture_light(atlas, corner, on, p, facing, lit, bad);
    } else if (under || over) {
        light = flat_light(atlas, corner, on, under, bad);
        float e = 0.12;
        float lx = flat_light(atlas, corner, on + vec2(e, 0.0), under, bad).r;
        float lz = flat_light(atlas, corner, on + vec2(0.0, e), under, bad).r;
        lean = vec2(lx - light.r, lz - light.r) / max(light.r, 0.02) / e;
        // where the walls stand
        float near = 1.0;
        if (is_wall(atlas, corner, spot + ivec2(1, 0))) near = min(near, 1.0 - inside.x);
        if (is_wall(atlas, corner, spot - ivec2(1, 0))) near = min(near, inside.x);
        float nearz = 1.0;
        if (is_wall(atlas, corner, spot + ivec2(0, 1))) nearz = min(nearz, 1.0 - inside.y);
        if (is_wall(atlas, corner, spot - ivec2(0, 1))) nearz = min(nearz, inside.y);
        corner_dark = (1.0 - 0.34 * exp(-near * 15.0)) * (1.0 - 0.34 * exp(-nearz * 15.0));
        // and the softer shade further out, around their corners too
        float away = 1.0;
        for (int k = -1; k <= 1; k++) {
            for (int i = -1; i <= 1; i++) {
                if ((i != 0 || k != 0) && is_wall(atlas, corner, spot + ivec2(i, k))) {
                    vec2 d = max(max(vec2(float(i), float(k)) - inside, inside - vec2(float(i + 1), float(k + 1))), 0.0);
                    away = min(away, length(d));
                }
            }
        }
        corner_dark *= 1.0 - 0.26 * exp(-away * 4.6);
    } else {
        int side = n.x < -0.5 ? 0 : n.x > 0.5 ? 1 : n.z < -0.5 ? 2 : 3;
        ivec3 slot = plan(atlas, corner, spot, side);
        int number = slot.r + slot.g * 256 - 1;
        float along = side < 2 ? inside.y : inside.x;
        float down = clamp(TOP - p.y, 0.0, TOP);
        if (number >= 0) {
            vec2 at = vec2(corner) + vec2(float(number % 170) * 12.0, 1024.0 + float(number / 170) * 28.0) + 2.0;
            light = unpack_light(smooth_light(atlas, at + vec2(along, down) * 8.0), bad);
        } else {
            light = mix(flat_light(atlas, corner, out_.xz + vec2(to), true, bad), flat_light(atlas, corner, out_.xz + vec2(to), false, bad), clamp(down / TOP, 0.0, 1.0));
        }
        ivec2 go = side < 2 ? ivec2(0, 1) : ivec2(1, 0);
        float near = 1.0;
        if (is_wall(atlas, corner, spot + go)) near = min(near, 1.0 - along);
        if (is_wall(atlas, corner, spot - go)) near = min(near, along);
        corner_dark = (1.0 - 0.30 * exp(-near * 13.0)) * (1.0 - 0.30 * exp(-down * 16.0));
        corner_dark *= (1.0 - 0.18 * exp(-near * 4.0)) * (1.0 - 0.18 * exp(-down * 3.6)) * (1.0 - 0.24 * exp(-max(p.y, 0.0) * 3.4));
    }

    // some rooms have been left longer than others
    float left = smoothstep(0.46, 0.70, stain(atlas, corner, p.xz / 60.0 + vec2(0.37, 0.11)).r);

    // ---- what it's made of

    vec3 color;
    vec3 gleam = vec3(0.0);
    float shine = 0.0;
    if (part == ivec2(0, 0)) {
        // Wallpaper. Up and to the right, as one looks at the wall
        float u = n.x > 0.5 ? -p.z : n.x < -0.5 ? p.z : n.z > 0.5 ? p.x : -p.x;
        float ux = n.x > 0.5 ? -px.z : n.x < -0.5 ? px.z : n.z > 0.5 ? px.x : -px.x;
        float uy = n.x > 0.5 ? -py.z : n.x < -0.5 ? py.z : n.z > 0.5 ? py.x : -py.x;
        vec2 at = vec2(u, -p.y);
        vec2 gx = vec2(ux, -px.y);
        vec2 gy = vec2(uy, -py.y);
        color = to_linear(surface(atlas, corner, vec2(0.0, 0.0), at, gx, gy, vec3(214.0, 190.0, 116.0), 0.03));
        vec3 bump = surface(atlas, corner, vec2(1.0, 0.0), at, gx, gy, vec3(129.0, 127.0, 140.0), 0.03) * 2.0 - 1.0;
        light *= 1.0 - 0.38 * bump.y;

        // no two walls are stained alike
        float plane = abs(n.x) > 0.5 ? p.x + n.x * 3.0 : p.z + 31.0 + n.z * 3.0;
        plane = floor(plane + 0.5);
        vec2 w = vec2(u, -p.y);
        vec3 big = stain(atlas, corner, w / vec2(12.0) + vec2(0.0, hash(vec2(plane, 1.0))));
        vec3 mid = stain(atlas, corner, w / vec2(5.0) + vec2(0.0, hash(vec2(plane, 2.0))));
        vec3 run = stain(atlas, corner, vec2(w.x / 6.0, -p.y / 9.0) + vec2(0.0, hash(vec2(plane, 3.0))));

        // each length of paper is its own, and there's a seam between two
        float strip = floor(u);
        float seam = min(fract(u), 1.0 - fract(u));
        float wide = max(length(vec2(ux, uy)), 0.004);
        color *= 1.0 + 0.055 * (hash(vec2(strip, plane)) - 0.5);
        color *= 1.0 - 0.16 * smoothstep(wide * 1.5, 0.0, seam) * min(1.0, 0.006 / wide);

        color = mix(vec3(dot(color, vec3(0.299, 0.587, 0.114))), color, 0.92);
        float age = smoothstep(0.42, 0.85, big.r) * mix(0.18, 0.75, left);
        color *= mix(vec3(1.0), vec3(0.80, 0.71, 0.52), age);
        float blot = smoothstep(0.60, 0.80, mid.g * 0.55 + big.g * 0.55) ;
        color *= mix(vec3(1.0), vec3(0.76, 0.64, 0.44), blot * mix(0.02, 0.55, left));
        // damp that ran down from the ceiling
        float reach = 2.0 * smoothstep(0.50, 0.80, big.r) * left + 0.05;
        float wet = smoothstep(0.52, 0.86, run.b) * smoothstep(reach, 0.0, TOP - p.y) * smoothstep(0.42, 0.62, big.g);
        color *= mix(vec3(1.0), vec3(0.62, 0.50, 0.33), wet * mix(0.0, 0.8, left));
        // dirt over the skirting
        float dirt = smoothstep(0.75, 0.0, p.y + 0.5 * mid.r - 0.15) * (0.35 + 0.65 * mid.g);
        color *= mix(vec3(1.0), vec3(0.64, 0.55, 0.40), dirt * mix(0.45, 0.9, left));
        corner_dark *= 1.0 - 0.35 * exp(-max(p.y - 0.09, 0.0) * 26.0);
        shine = 0.02;
    } else if (part == ivec2(2, 0)) {
        // Carpet
        vec2 gx = px.xz;
        vec2 gy = py.xz;
        color = to_linear(surface(atlas, corner, vec2(2.0, 0.0), p.xz, gx, gy, vec3(155.0, 138.0, 83.0), 0.02));
        vec3 bump = surface(atlas, corner, vec2(3.0, 0.0), p.xz, gx, gy, vec3(128.0, 127.0, 145.0), 0.02) * 2.0 - 1.0;
        light *= 1.0 - 0.30 * clamp(dot(bump.xy, lean), -1.0, 1.0) - 0.10 * bump.y + 0.22 * bump.z;
        vec3 big = stain(atlas, corner, p.xz / 20.0);
        vec3 mid = stain(atlas, corner, p.zx / 6.0);
        color *= vec3(0.86, 0.84, 0.86) * (0.86 + 0.28 * big.r);
        color *= mix(vec3(1.0), vec3(0.78, 0.71, 0.58), smoothstep(0.45, 0.95, mid.g) * mix(0.20, 0.7, left));
        // where it's wet
        float soak = big.g * 0.72 + mid.r * 0.30 + 0.10 * left - 0.06;
        float damp = smoothstep(0.65, 0.80, soak);
        color *= mix(vec3(1.0), vec3(0.52, 0.47, 0.40), damp * 0.62);
        shine = damp * 0.6;
        // under the furniture
        int set = set_at(base + cell);
        int here = 0;
        if (set > 0) {
            here = plan(atlas, corner, spot, set).b;
            float dark = 0.0;
            for (int k = -1; k <= 1; k++) {
                for (int i = -1; i <= 1; i++) {
                    dark = max(dark, shade_of(plan(atlas, corner, spot + ivec2(i, k), set).b, inside - vec2(float(i), float(k))));
                }
            }
            corner_dark *= 1.0 - dark;
        }
        // under a chair, and under what fell
        int thing = plan(atlas, corner, spot, 0).b;
        float middle = length(inside - 0.5);
        if ((thing & 64) != 0 && here == 0 && chair_at(base + cell)) {
            corner_dark *= 1.0 - 0.60 * smoothstep(0.52, 0.14, middle);
        }
        if ((thing & 128) != 0 && hole_at(base + cell)) {
            corner_dark *= 1.0 - 0.45 * smoothstep(0.52, 0.30, middle);
            color = mix(color, vec3(0.50, 0.46, 0.35), 0.35 * smoothstep(0.50, 0.95, mid.b * 0.4 + (0.70 - middle) * 0.9));
        }
    } else if (furniture) {
        color = to_linear(textureGrad(atlas, texcoord, tx, ty).rgb);
        float edge = pow(1.0 - abs(dot(normalize(eye), facing)), 5.0);
        if (texel.x > SHINY.x && texel.y > LIT && texel.y < MORE_THINGS) {
            // a window or a sign with a lamp in it, or a screen that's on
            light = vec3(1.25, 1.2, 1.08);
        } else if (texel.x > SHINY.x && texel.y < LIT) {
            gleam = mirrored(atlas, corner, p, base, reflect(normalize(eye), facing), bad) * (0.045 + 0.7 * edge) * min(lit * 1.6 + 0.1, 1.0);
        } else {
            gleam = light * edge * 0.10;
        }
    } else if (part == ivec2(0, 1) && p.y < 1.0) {
        // a tile that came down
        color = to_linear(textureGrad(atlas, texcoord, tx, ty).rgb) * (over ? 0.58 : 0.36);
        color *= mix(vec3(1.0), vec3(0.80, 0.70, 0.52), smoothstep(0.4, 0.7, stain(atlas, corner, texel / 512.0 * 0.7).g));
    } else if (part == ivec2(0, 1)) {
        // Ceiling tiles, some of them turned around
        vec2 tile = vec2(floor(p.x * 2.0), floor(p.z));
        vec2 q = p.xz;
        vec2 turn = vec2(1.0);
        float r = hash(tile);
        if (fract(r * 7.0) < 0.5) {
            q = vec2(tile.x * 0.5 + 0.5 - (p.x - tile.x * 0.5), tile.y + 1.0 - (p.z - tile.y));
            turn = vec2(-1.0);
        }
        q += vec2(0.5 * floor(fract(r * 31.0) * 2.0), 0.0);
        vec2 gx = px.xz * turn;
        vec2 gy = py.xz * turn;
        color = to_linear(surface(atlas, corner, vec2(0.0, 1.0), q, gx, gy, vec3(212.0, 204.0, 171.0), 0.016));
        vec3 bump = surface(atlas, corner, vec2(1.0, 1.0), q, gx, gy, vec3(127.0, 127.0, 116.0), 0.016) * 2.0 - 1.0;
        // a tile never hangs quite straight
        vec2 hang = vec2(hash(tile + 11.0), hash(tile + 23.0)) - 0.5;
        light *= 1.0 + clamp(dot(bump.xy * turn, lean) * 0.6, -0.4, 0.4) + dot(hang, lean) * 0.10;
        vec2 from = fract(vec2(p.x * 2.0, p.z)) - 0.5;
        // the bars between them, a little wider far away so they don't get lost
        vec2 to_bar = vec2(0.25 - 0.5 * abs(from.x), 0.5 - abs(from.y));
        vec2 wide = max(abs(px.xz) + abs(py.xz), 0.0005);
        vec2 thick = 0.0158 + 0.22 * min(wide, 0.09);
        float metal = max(line_cover(to_bar.x, thick.x, wide.x), line_cover(to_bar.y, thick.y, wide.y));
        color *= 1.0 + 0.13 * (r - 0.6) * (1.0 - metal);
        // each tile sits back from its bars, in their shade
        vec2 back = max(to_bar - 0.0158, 0.0);
        color *= 1.0 - (0.15 * (exp(-back.x * 26.0) + exp(-back.y * 26.0))) * (1.0 - metal);
        color = mix(color, vec3(0.80, 0.75, 0.56), metal * smoothstep(0.004, 0.03, max(wide.x, wide.y)));
        vec3 big = stain(atlas, corner, p.xz / 15.0 + 0.3);
        vec3 mid = stain(atlas, corner, p.xz / 4.0);
        color *= mix(vec3(1.0), vec3(0.90, 0.84, 0.70), smoothstep(0.35, 0.8, big.r));
        // where water came through and dried: brown at the edge it dried from, faint inside, and once more further in
        float level = big.g * 0.74 + mid.g * 0.28 + 0.16 * (hash(tile + 5.0) - 0.5) + 0.17 * left - 0.200 - 0.655;
        float wet = smoothstep(-0.012, 0.012, level);
        float rim = wet * exp(-max(level, 0.0) * 34.0);
        float again = smoothstep(0.045, 0.060, level) * exp(-max(level - 0.060, 0.0) * 40.0);
        float brown = (0.24 * wet + 0.62 * rim + 0.34 * again) * (1.0 - metal * 0.75);
        color *= mix(vec3(1.0), vec3(0.66, 0.47, 0.25), brown);
        color *= 1.0 - 0.10 * smoothstep(-0.10, 0.0, level) * (1.0 - wet);
    } else {
        // Lamps, vents, sockets and skirting have their own places in the texture
        color = to_linear(textureGrad(atlas, texcoord, tx, ty).rgb);
        vec2 in_part = texel - vec2(1024.0, 512.0);
        if (in_part.x < 240.0 && in_part.y < 480.0) {
            int lamp = plan(atlas, corner, ivec2(floor(on)), 0).b & 15;
            float on = lamp == 1 ? 1.0 : lamp == 2 ? bad : 0.0;
            float edge = min(min(in_part.x, 240.0 - in_part.x), min(in_part.y, 480.0 - in_part.y));
            // from far off the frame can't be told from the glass
            float blur = min(0.5 * max(length(tx), length(ty)) * float(textureSize(atlas, 0).x), 14.0);
            float glass = smoothstep(15.0 - blur, 18.0 - blur, edge);
            // tubes age, and not all alike
            float age = hash(floor(p.xz) + 3.0);
            vec3 white = mix(vec3(1.0, 0.965, 0.80), vec3(1.0, 0.92, 0.66), age * age);
            light = mix(light + on * 2.0, light * 0.55 + white * on * (9.0 + 3.0 * age), glass);
            lamp_on = step(0.5, glass) * step(0.6, on);
            lamp_color = vec3(1.0, 1.0 - 0.02 * (1.0 - color.g) - 0.015 * age * age, 0.96 - 0.24 * (1.0 - color.b) - 0.12 * age * age);
            corner_dark = 1.0;
        } else if (p.y > TOP + 0.003) {
            // up in the dark, over the tiles
            light = light * exp(-(p.y - TOP) * 7.0) * 0.5;
            int lamp = plan(atlas, corner, ivec2(floor(on)), 0).b & 15;
            float on = lamp == 1 ? 1.0 : lamp == 2 ? bad : 0.0;
            light += on * vec3(2.4, 2.3, 1.9);
            // from far off a lamp's frame is as bright as the lamp
            lamp_on = step(0.03, max(length(px), length(py))) * step(0.6, on);
            lamp_color = vec3(1.0, 0.98, 0.84);
        } else if (in_part.y < 40.0 && in_part.x >= 256.0 && p.y < 0.2) {
            // skirting
            vec3 mid = stain(atlas, corner, vec2(p.x + p.z, p.y) / 5.0);
            color *= mix(vec3(1.0), vec3(0.66, 0.58, 0.44), smoothstep(0.35, 0.75, mid.g));
            color *= mix(0.55, 1.0, smoothstep(0.0, 0.02, p.y));
        }
    }

    // a wall right by a lamp doesn't burn out
    float most = max(light.r, light.g);
    light *= lamp_on > 0.5 ? 1.0 : 1.0 / (1.0 + 0.42 * max(most - 0.75, 0.0));
    if (under && part == ivec2(0, 1)) {
        light = mix(light, vec3(dot(light, vec3(0.299, 0.587, 0.114))), 0.26) * 1.08;
    }
    light *= corner_dark;
    vec3 c = color * light + gleam;

    // light off the wet carpet, and a little off everything seen from low down
    float slant = 1.0 - abs(dot(normalize(eye), n));
    if (shine > 0.0) {
        vec3 r = reflect(normalize(eye), n);
        float up = over ? (TOP - p.y) / max(r.y, 0.06) : 0.0;
        vec3 seen = light;
        if (over) {
            // that can be in the next piece
            vec2 there = p.xz + r.xz * min(up, 6.0);
            // and behind a wall, which nothing here checks, so a dark room doesn't shine with the light of the one next to it
            seen = min(flat_light(atlas, corner, there + vec2(to_sheet(base + ivec2(floor(there))) + base), true, bad), 2.5 * flat_light(atlas, corner, on, true, bad));
        }
        c += seen * shine * (0.02 + 0.5 * pow(slant, 5.0)) * 0.55;
    }

    // stale air
    float haze = 1.0 - exp(-max(dist - 2.0, 0.0) * 0.011);
    c = mix(c, vec3(0.42, 0.36, 0.17) * 0.75, haze * clamp(light.r * 1.4, 0.05, 1.0));

    return lamp_on > 0.5 ? lamp_color : min(expose(c), vec3(0.98));
}
