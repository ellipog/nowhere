// What shiny things show of the room. A ray goes from block to block over the plan until something is in its way.

// The colours of things that are only seen in a reflection, as light.
const vec3 PAPER = vec3(0.60, 0.46, 0.17);
const vec3 TILES = vec3(0.62, 0.68, 0.64);
const vec3 PAINT = vec3(0.13, 0.22, 0.16);
const vec3 PLASTER = vec3(0.56, 0.54, 0.44);
const vec3 CEILING = vec3(0.60, 0.55, 0.38);
const vec3 CARPET = vec3(0.22, 0.17, 0.07);
const vec3 WOOD = vec3(0.055, 0.022, 0.012);
const vec3 DAMASK = vec3(0.16, 0.035, 0.028);
const vec3 CONCRETE = vec3(0.30, 0.30, 0.28);

// What a wall is made of `y` blocks up, as seen in something, and the floor.
vec3 wall_seen(float y, Now now) {
    if (now.other <= 0.0) {
        return PAPER;
    }
    vec3 c = now.area.z > 0.0 ? TILES : now.cellar > 0.0 ? CONCRETE : now.hotel > 0.0 ? mix(WOOD, DAMASK, smoothstep(-0.02, 0.02, y - 1.0)) : mix(PAINT, PLASTER, smoothstep(-0.02, 0.02, y - 1.25));
    return mix(PAPER, c, smoothstep(0.4, 0.6, now.other));
}

vec3 floor_seen(Now now) {
    return mix(CARPET, now.area.z > 0.0 ? TILES * 0.8 : now.cellar > 0.0 ? CONCRETE * 0.8 : now.hotel > 0.0 ? DAMASK * 0.6 : PAINT * 1.6, now.other);
}

// How far along a ray a box is that it goes into, or a lot. The ray starts `at` in the block.
float to_box(vec3 at, vec3 inv, vec3 low, vec3 high) {
    vec3 a = (low - at) * inv;
    vec3 b = (high - at) * inv;
    vec3 near = min(a, b);
    vec3 far = max(a, b);
    float t = max(max(near.x, near.y), near.z);
    return t > 0.0 && t < min(min(far.x, far.y), far.z) ? t : 1e6;
}

// Which of a box's sides a ray comes in through.
vec3 side_of(vec3 at, vec3 inv, vec3 low, vec3 high) {
    vec3 near = min((low - at) * inv, (high - at) * inv);
    return -sign(inv) * (near.x > near.y && near.x > near.z ? vec3(1.0, 0.0, 0.0) : near.y > near.z ? vec3(0.0, 1.0, 0.0) : vec3(0.0, 0.0, 1.0));
}

// The light that comes back from where a ray ends, and how far off that is. `r` goes away from `p`, and `rough` blurs what's far. `faces`
// is which way what's there faces if that's the room itself, or 0 for what stands in it.
vec4 traced(sampler2D atlas, ivec2 corner, vec3 p, ivec2 base, vec3 eye, vec3 r, float rough, Now now, out vec3 faces) {
    r = mix(r, vec3(1e-4), lessThan(abs(r), vec3(1e-4)));
    vec3 inv = 1.0 / r;
    ivec2 go = ivec2(sign(r.xz));
    ivec2 cell = ivec2(floor(p.xz));
    vec2 next = (vec2(cell) + max(vec2(go), 0.0) - p.xz) * inv.xz;
    float end = ((r.y > 0.0 ? TOP : 0.0) - p.y) * inv.y;
    vec2 size = vec2(textureSize(atlas, 0));

    ivec2 to = to_sheet(base + cell) + base;
    ivec2 piece = (base + cell + SIDE * 2000000) / SIDE;
    int set = set_at(base + cell);
    float t = 0.0;
    vec3 seen = vec3(0.0);
    vec3 n = vec3(0.0, -sign(r.y), 0.0);
    bool met = false;
    ivec2 before = cell;
    int its = set;
    int which_ = -1;
    for (int i = 0; i < 30; i++) {
        float out_ = min(next.x, next.y);
        ivec3 thing = thing_at(atlas, corner, cell + to, set, base + cell);
        if (thing.y > 0) {
            vec3 at = vec3(p.x - float(cell.x), p.y, p.z - float(cell.y));
            float there = 1e6;
            int which = 0;
            for (int b = 0; b < thing.y; b++) {
                vec3 low;
                vec3 high;
                box_of(atlas, corner, thing.x + b, low, high);
                float s = to_box(at, inv, low, high);
                if (s < there) {
                    there = s;
                    which = thing.x + b;
                    n = side_of(at, inv, low, high);
                }
            }
            if (there < min(out_, end) + 1e-3) {
                at = p + r * there;
                vec3 lit = unpack_light(textureLod(atlas, (vec2(corner) + FLOOR_LIGHT + mod(at.xz + n.xz * 0.2 + vec2(to), vec2(SHEET)) * 8.0) / size, 0.0).rgb, now);
                seen = color_of(atlas, corner, which) * lit * (0.62 + 0.38 * n.y) * (0.55 + 0.45 * smoothstep(0.0, 0.9, at.y));
                t = there;
                met = true;
                which_ = which;
                before = cell;
                its = set;
                break;
            }
            n = vec3(0.0, -sign(r.y), 0.0);
        }
        if (out_ >= end) {
            t = end;
            break;
        }
        t = out_;
        bool x = next.x < next.y;
        ivec2 was = cell + to;
        before = cell;
        its = set;
        cell += x ? ivec2(go.x, 0) : ivec2(0, go.y);
        next += x ? vec2(abs(inv.x), 0.0) : vec2(0.0, abs(inv.z));
        ivec2 now_in = (base + cell + SIDE * 2000000) / SIDE;
        if (now_in != piece) {
            piece = now_in;
            to = to_sheet(base + cell) + base;
            set = set_at(base + cell);
        }
        int b = plan(atlas, corner, cell + to, 0).b;
        vec3 at = p + r * t;
        if ((b & 16) != 0 || (b & 32) != 0 && at.y > HEAD) {
            int side = x ? (go.x > 0 ? 0 : 1) : (go.y > 0 ? 2 : 3);
            n = x ? vec3(-float(go.x), 0.0, 0.0) : vec3(0.0, 0.0, -float(go.y));
            ivec3 slot = plan(atlas, corner, was, side);
            int number = slot.r + slot.g * 256 - 1;
            vec3 lit;
            if (number >= 0) {
                lit = unpack_light(textureLod(atlas, wall_tile(corner, number, fract(x ? at.z : at.x), clamp(TOP - at.y, 0.0, TOP)) / size, 0.0).rgb, now);
            } else {
                lit = unpack_light(textureLod(atlas, (vec2(corner) + FLOOR_LIGHT + mod(at.xz + n.xz * 0.1 + vec2(to), vec2(SHEET)) * 8.0) / size, 0.0).rgb, now);
            }
            vec3 color = wall_seen(at.y, now);
            float foot = smoothstep(0.02 + 0.3 * rough, 0.0, at.y - 0.10);
            seen = lit * color * (1.0 - 0.35 * foot) * (1.0 - 0.3 * exp(-at.y * 3.4));
            met = true;
            break;
        }
    }
    vec3 at = p + r * t;
    faces = met && which_ >= 0 ? vec3(0.0) : n;
    if (!met) {
        bool up = r.y > 0.0;
        vec2 there = at.xz + vec2(to);
        vec3 lit = unpack_light(textureLod(atlas, (vec2(corner) + (up ? CEILING_LIGHT + mod(there, vec2(SHEET)) * 4.0 : FLOOR_LIGHT + mod(there, vec2(SHEET)) * 8.0)) / size, 0.0).rgb, now);
        seen = lit * (up ? mix(CEILING, CONCRETE, now.cellar) : floor_seen(now));
        if (up) {
            int lamp = plan(atlas, corner, cell + to, 0).b & 15;
            if (lamp > 0) {
                vec2 q = at.xz - vec2(cell);
                float soft = 0.02 + rough * t;
                float glass = smoothstep(-soft, soft, min(q.x, 0.5 - q.x)) * smoothstep(-soft, soft, min(q.y, 1.0 - q.y));
                seen += glass * lamp_on(lamp, lamp_of(cell), now) * vec3(9.0, 8.6, 6.6) / (1.0 + rough * t * 2.0);
            }
        }
    }
    seen += camera_lamp(eye + r * t, n, now) * (met ? 0.3 : 0.2);
    if (met && its > 0) {
        ivec2 on_sheet = (before + to_sheet(base + before) + base + SHEET * 4) % SHEET;
        ivec3 near = whole_texel(atlas, corner + glows_at(its) + on_sheet);
        if (near != ivec3(0)) {
            seen += shines_at(atlas, corner, near, before, cell, base, at, n, its, now);
        }
    }
    // it's a long way, with the same stale air
    return vec4(mix(seen, vec3(0.30, 0.26, 0.13) * min(seen.r * 2.0, 1.0), 1.0 - exp(-t * 0.02)), t);
}

// What's on a wall, a floor or a ceiling that's seen in a mirror or through a door, times its colour. A pixel is `wide` there.
vec3 fine_print(sampler2D atlas, ivec2 corner, vec3 at, vec3 n, float wide, Now now) {
    vec2 q = abs(n.y) > 0.5 ? at.xz : vec2(abs(n.x) > 0.5 ? -at.z * n.x : at.x * n.z, -at.y);
    vec3 big = stain(atlas, corner, q / 5.0 + n.xz * 0.37 + n.y * 0.61);
    float c = 0.88 + 0.24 * big.g;
    if (now.other > 0.0) {
        // tiles in the pools, and marks of the boards in a cellar
        float w = max(wide * 8.0, 0.01);
        vec2 off = 0.5 - abs(fract(q * 8.0) - 0.5);
        float joint = now.area.z > 0.0 && n.y > -0.5 ? max(line_cover(off.x, 0.03, w), line_cover(off.y, 0.03, w)) : now.cellar > 0.0 && n.y == 0.0 ? 0.6 * line_cover(0.5 - abs(fract(q.y * 4.0) - 0.5), 0.02, wide * 4.0) : 0.0;
        return vec3(c * (1.0 - 0.6 * joint));
    }
    if (n.y < -0.5) {
        vec2 bar = vec2(0.25 - 0.5 * abs(fract(q.x * 2.0) - 0.5), 0.5 - abs(fract(q.y) - 0.5));
        return vec3(c * (1.0 + 0.25 * max(line_cover(bar.x, 0.016, wide), line_cover(bar.y, 0.016, wide))));
    }
    vec3 mean = n.y > 0.5 ? vec3(155.0, 138.0, 83.0) : vec3(214.0, 190.0, 116.0);
    vec3 has = to_linear(surface(atlas, corner, vec2(n.y > 0.5 ? 2.0 : 0.0, 0.0), q, vec2(wide, 0.0), vec2(0.0, wide), mean, 0.03)) / to_linear(mean / 255.0);
    // the skirting is wood
    return c * (n.y < 0.5 && at.y < 0.09 ? vec3(1.15, 1.25, 1.9) : has);
}

// What metal and glass on the furniture show, which is small: the ceiling and its lamps, a little blurred.
vec3 mirrored(sampler2D atlas, ivec2 corner, vec3 p, ivec2 base, vec3 r, Now now) {
    if (r.y < 0.02) {
        vec2 there = p.xz + r.xz * min(-p.y / min(r.y, -0.05), 5.0);
        return 0.12 * flat_light(atlas, corner, there + vec2(to_sheet(base + ivec2(floor(there))) + base), false, now);
    }
    float up = (TOP - p.y) / r.y;
    vec2 there = p.xz + r.xz * min(up, 12.0);
    ivec2 cell = ivec2(floor(there));
    ivec2 to = to_sheet(base + cell) + base;
    vec3 seen = 0.5 * flat_light(atlas, corner, there + vec2(to), true, now);
    int lamp = plan(atlas, corner, cell + to, 0).b & 15;
    vec2 q = there - vec2(cell);
    float soft = 0.03 + 0.03 * up;
    float glass = smoothstep(-soft, soft, min(q.x, 0.5 - q.x)) * smoothstep(-soft, soft, min(q.y, 1.0 - q.y));
    return seen + glass * exp(-up * 0.12) * lamp_on(lamp, lamp_of(cell), now) * vec3(7.0, 6.7, 5.2);
}
