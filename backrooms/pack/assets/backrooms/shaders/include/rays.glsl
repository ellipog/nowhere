// What shiny things show of the room. A ray goes from block to block over the plan until something is in its way.

// The colours of things that are only seen in a reflection, as light.
const vec3 PAPER = vec3(0.60, 0.46, 0.17);
const vec3 TILES = vec3(0.62, 0.68, 0.64);
const vec3 PAINT = vec3(0.13, 0.22, 0.16);
const vec3 PLASTER = vec3(0.56, 0.54, 0.44);
const vec3 CEILING = vec3(0.60, 0.55, 0.38);
const vec3 CARPET = vec3(0.22, 0.17, 0.07);
const vec3 THINGS_THERE = vec3(0.26, 0.22, 0.16);

// How far along a ray a box is that it goes into, or a lot. The ray starts `at` in the block.
float to_box(vec3 at, vec3 inv, vec3 low, vec3 high) {
    vec3 a = (low - at) * inv;
    vec3 b = (high - at) * inv;
    vec3 near = min(a, b);
    vec3 far = max(a, b);
    float t = max(max(near.x, near.y), near.z);
    return t > 0.0 && t < min(min(far.x, far.y), far.z) ? t : 1e6;
}

// The same for what stands in a block, by its number in the plan. It's all boxes.
float to_thing(int thing, vec3 at, vec3 inv) {
    int kind = thing & 7;
    int more = thing >> 3 & 3;
    if (thing == 0 || kind == 7) {
        return 1e6;
    }
    if ((thing & 32) != 0) {
        float a = to_box(at, inv, vec3((thing & 8) != 0 ? 0.0 : 0.47, 0.0, 0.47), vec3((thing & 2) != 0 ? 1.0 : 0.53, 1.6, 0.53));
        float b = to_box(at, inv, vec3(0.47, 0.0, (thing & 1) != 0 ? 0.0 : 0.47), vec3(0.53, 1.6, (thing & 4) != 0 ? 1.0 : 0.53));
        return min(a, b);
    }
    if (kind == 1 || kind == 2 || kind == 6 || thing >= 64) {
        vec2 low;
        vec2 high;
        against_wall(thing, low, high);
        return to_box(at, inv, vec3(low.x, 0.0, low.y), vec3(high.x, thing >= 64 ? 1.3 : kind == 1 ? 1.35 : 1.9, high.y));
    }
    if (kind == 3) {
        return to_box(at, inv, vec3(0.34, 0.0, 0.34), vec3(0.66, 0.4, 0.66));
    }
    if (kind == 4) {
        return to_box(at, inv, vec3(0.0, 0.70, 0.0), vec3(1.0, 0.75, 1.0));
    }
    return to_box(at, inv, vec3(0.1, 0.0, 0.1), vec3(0.9, more == 0 ? 0.4 : 0.9, 0.9));
}

// The light that comes back from where a ray ends, and how far off that is. `r` goes away from `p`, and `rough` blurs what's far.
vec4 traced(sampler2D atlas, ivec2 corner, vec3 p, ivec2 base, vec3 eye, vec3 r, float rough, Now now) {
    r = mix(r, vec3(1e-4), lessThan(abs(r), vec3(1e-4)));
    vec3 inv = 1.0 / r;
    ivec2 go = ivec2(sign(r.xz));
    ivec2 cell = ivec2(floor(p.xz));
    vec2 next = (vec2(cell) + max(vec2(go), 0.0) - p.xz) * inv.xz;
    float end = ((r.y > 0.0 ? TOP : 0.0) - p.y) * inv.y;
    vec2 size = vec2(textureSize(atlas, 0));

    ivec2 to = to_sheet(base + cell) + base;
    ivec2 piece = (base + cell + SIDE * 2000000) / SIDE;
    int set = now.area.z > 0.0 ? 0 : set_at(base + cell);
    float t = 0.0;
    vec3 seen = vec3(0.0);
    vec3 n = vec3(0.0, -sign(r.y), 0.0);
    bool met = false;
    for (int i = 0; i < 30; i++) {
        float out_ = min(next.x, next.y);
        if (set > 0) {
            int thing = plan(atlas, corner, cell + to, set).b;
            float there = to_thing(thing, vec3(p.x - float(cell.x), p.y, p.z - float(cell.y)), inv);
            if (there < min(out_, end) + 1e-3) {
                vec3 at = p + r * there;
                vec3 lit = unpack_light(textureLod(atlas, (vec2(corner) + FLOOR_LIGHT + mod(at.xz + vec2(to), vec2(SHEET)) * 8.0) / size, 0.0).rgb, now);
                seen = THINGS_THERE * lit * 0.7;
                n = -r;
                t = there;
                met = true;
                break;
            }
        }
        if (out_ >= end) {
            t = end;
            break;
        }
        t = out_;
        bool x = next.x < next.y;
        ivec2 was = cell + to;
        cell += x ? ivec2(go.x, 0) : ivec2(0, go.y);
        next += x ? vec2(abs(inv.x), 0.0) : vec2(0.0, abs(inv.z));
        ivec2 now_in = (base + cell + SIDE * 2000000) / SIDE;
        if (now_in != piece) {
            piece = now_in;
            to = to_sheet(base + cell) + base;
            set = now.area.z > 0.0 ? 0 : set_at(base + cell);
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
            vec3 paint = mix(PAINT, PLASTER, smoothstep(-0.02, 0.02, at.y - 1.25));
            vec3 color = mix(mix(PAPER, TILES, smoothstep(0.4, 0.6, now.area.z)), paint, smoothstep(0.4, 0.6, now.area.w));
            float foot = smoothstep(0.02 + 0.3 * rough, 0.0, at.y - 0.10);
            seen = lit * color * (1.0 - 0.35 * foot) * (1.0 - 0.3 * exp(-at.y * 3.4));
            met = true;
            break;
        }
    }
    vec3 at = p + r * t;
    if (!met) {
        bool up = r.y > 0.0;
        vec2 there = at.xz + vec2(to);
        vec3 lit = unpack_light(textureLod(atlas, (vec2(corner) + (up ? CEILING_LIGHT + mod(there, vec2(SHEET)) * 4.0 : FLOOR_LIGHT + mod(there, vec2(SHEET)) * 8.0)) / size, 0.0).rgb, now);
        seen = lit * (up ? CEILING : mix(mix(CARPET, TILES * 0.8, now.area.z), PAINT * 1.6, now.area.w));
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
    // it's a long way, with the same stale air
    return vec4(mix(seen, vec3(0.30, 0.26, 0.13) * min(seen.r * 2.0, 1.0), 1.0 - exp(-t * 0.02)), t);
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
