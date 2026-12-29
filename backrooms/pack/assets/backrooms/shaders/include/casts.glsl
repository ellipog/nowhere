// The shade of what doesn't stay the same: furniture that can turn, and the Stitcher. The texture can't say where those are, so they bring
// faces along that are laid on what's around them, and this says how dark they are there. It comes after solids.glsl. tools/casts.calx makes
// the faces and has the same numbers.

const int CASTS_ROW = 3839;
const int CASTS_RIGHT = 255;
const int CASTS_STITCHER = 256;
const int CASTS_ACROSS = 7;
const int CASTS_CEILING = 49;
const int CASTS_WALLS = 98;
const int CASTS_SKIRTING = 126;
// How far before a wall the face is, and before its skirting, which is this high.
const float CASTS_OFF = 0.002;
const float SKIRTING_OUT = 0.0225;
const float SKIRTING_HIGH = 0.0907;

// How see-through black has to be to take as much of what's there as the light it leaves, `left`. The picture has been through a curve, so
// that depends on how bright it is.
float as_shade(float light, float left, vec3 n) {
    float whole = light * (n.y > 0.5 ? 0.20 : 0.45);
    return 1.0 - expose(vec3(whole * left)).g / max(expose(vec3(whole)).g, 0.001);
}

// How bright a place is with nothing there. `on` is where that is on the sheet.
float light_before(sampler2D atlas, ivec2 corner, vec2 on, float y, vec3 n, Now now) {
    if (abs(n.y) > 0.5) {
        return flat_light(atlas, corner, on, n.y < 0.0, now).r;
    }
    return mix(flat_light(atlas, corner, on, false, now).r, flat_light(atlas, corner, on, true, now).r, clamp(y / TOP, 0.0, 1.0));
}

vec4 lamps_give(Lamps all, vec3 n) {
    vec4 far = all.east * all.east + all.south * all.south + all.up * all.up;
    return max(all.east * n.x + all.south * n.z + all.up * n.y, 0.0) * all.up / (far * far + 0.05) * all.power;
}

// The shade of some of the boxes on a place, `p` from `base`. `of` is the first of them, how many there are, and the block they're counted
// from. Those of the cursed pieces go further, and have 16 more to that number.
float shade_of(sampler2D atlas, ivec2 corner, vec3 p, vec3 n, ivec2 base, ivec4 of, Now now) {
    ivec2 cell = ivec2(floor((p + n * 0.012).xz));
    // those by the furniture. With those by each place its shade would end where the next block has others
    Lamps all = lamps_by(atlas, corner, p, base, of.zw, now);
    vec4 stays = vec4(1.0);
    float open = 1.0;
    bool wide = of.y > 15;
    int last = of.x + (of.y & 15);
    for (int i = of.x; i < last; i++) {
        vec3 low;
        vec3 high;
        if (wide) {
            low = texelFetch(atlas, corner + number_at(i * 3), 0).rgb * 3.0 - vec3(1.0, 0.0, 1.0);
            high = texelFetch(atlas, corner + number_at(i * 3 + 1), 0).rgb * 3.0 - vec3(1.0, 0.0, 1.0);
        } else {
            box_of(atlas, corner, i, low, high);
        }
        vec3 from = vec3(float(of.z) - p.x, -p.y, float(of.w) - p.z);
        low += from;
        high += from;
        vec3 out_ = max(max(low, -high), 0.0);
        float near = max(out_.x, out_.z);
        float reach = min(REACH, 0.35 + (high.y + p.y) * 0.6);
        if (near > reach) {
            continue;
        }
        vec3 l = abs(n.y) > 0.5 ? low : abs(n.x) > 0.5 ? low.yxz : low.xzy;
        vec3 h = abs(n.y) > 0.5 ? high : abs(n.x) > 0.5 ? high.yxz : high.xzy;
        if (n.x + n.y + n.z < 0.0) {
            float y = -h.y;
            h.y = -l.y;
            l.y = y;
        }
        float counts = smoothstep(reach, reach * 0.6, near) * mix(0.35, 1.0, smoothstep(0.08, 0.22, h.y));
        if (high.y > 0.0) {
            stays *= 1.0 - counts * hides(low, high, all.east, all.south, all.up);
        }
        if (h.y > 0.0) {
            open *= 1.0 - 0.92 * counts * covers(l, h);
        }
    }
    float light = light_before(atlas, corner, (p + n * 0.012).xz + vec2(to_sheet(base + cell) + base), p.y, n, now);
    return as_shade(light, light_left(lamps_give(all, n), stays, open, light), n);
}

// The same of a bone: its middle, half of it from there, and how thick it is. It's not a box, so it's how near it comes to the way to each lamp.
float shade_of_bone(sampler2D atlas, ivec2 corner, vec3 p, vec3 n, ivec2 base, vec3 middle, vec3 half_, float thick, Now now) {
    vec3 at = middle - p;
    float fades = smoothstep(2.3, 1.1, max(abs(at.x), abs(at.z)));
    if (fades <= 0.0) {
        return 0.0;
    }
    ivec2 cell = ivec2(floor((p + n * 0.012).xz));
    ivec2 to = to_sheet(base + cell) + base;
    // the faces are larger than that, and go past the ends of walls and into them
    if (is_wall(atlas, corner, cell + to) || abs(n.y) < 0.5 && !is_wall(atlas, corner, cell + to - ivec2(round(n.xz)))) {
        return 0.0;
    }
    Lamps all = lamps_by(atlas, corner, p, base, ivec2(floor(middle.xz)), now);
    vec4 stays;
    float long_ = max(dot(half_, half_), 1e-5);
    for (int k = 0; k < 4; k++) {
        // where the way to the lamp and the bone are the nearest to each other
        vec3 way = vec3(all.east[k], all.up, all.south[k]);
        float a = dot(way, way);
        float b = dot(way, half_);
        float u = clamp((b * dot(at, way) - a * dot(at, half_)) / max(a * long_ - b * b, 1e-5), -1.0, 1.0);
        float t = clamp(dot(at + half_ * u, way) / a, 0.0, 1.0);
        float off = length(at + half_ * u - way * t);
        float soft = 0.30 * t + 0.012;
        stays[k] = 1.0 - fades * clamp((min(off + soft, thick) - max(off - soft, -thick)) / (2.0 * soft), 0.0, 1.0);
    }
    // and what it hides of all that's around
    vec3 near = at + half_ * clamp(-dot(at, half_) / long_, -1.0, 1.0);
    float far = length(near);
    float open = 1.0 - 0.8 * clamp(thick / max(far, thick), 0.0, 1.0) * clamp(dot(near, n) / max(far, 0.001), 0.0, 1.0) * smoothstep(0.9, 0.1, far);
    float light = light_before(atlas, corner, (p + n * 0.012).xz + vec2(to), p.y, n, now);
    return as_shade(light, light_left(lamps_give(all, n), stays, open, light), n);
}
