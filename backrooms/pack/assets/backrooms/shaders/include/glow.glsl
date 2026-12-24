// The light that what shines by itself throws on what's around it.

// How much of a light gets to a place, past the walls. `p` is from `base`, and `g` is the light from `p`. It's in the block
// `from_`, which isn't in its way. What the furniture hides is up to solids.glsl.
float gets_there(sampler2D atlas, ivec2 corner, vec3 p, vec3 g, vec2 wide, ivec2 base, ivec2 from_) {
    bool east = abs(g.x) > abs(g.z);
    vec2 from = east ? p.xz : p.zx;
    vec2 go = east ? g.xz : g.zx;
    int a = int(floor(from.x));
    int b = int(floor(from.x + go.x));
    int step_ = b < a ? -1 : 1;
    float hidden = 0.0;
    ivec2 piece = ivec2(-1);
    ivec2 to = ivec2(0);
    for (int i = 0; i < 9; i++) {
        int column = a + i * step_;
        // how far to the side the way is there, and a little to both sides of that
        float s0 = clamp((float(column) - from.x) / go.x, 0.0, 1.0);
        float s1 = clamp((float(column + 1) - from.x) / go.x, 0.0, 1.0);
        float r0 = from.y + go.y * s0;
        float r1 = from.y + go.y * s1;
        int row = int(floor(min(r0, r1) - 0.18));
        int until = int(floor(max(r0, r1) + 0.18));
        for (; row <= until; row++) {
            ivec2 there = east ? ivec2(column, row) : ivec2(row, column);
            ivec2 its = (base + there + SIDE * 2000000) / SIDE;
            if (its != piece) {
                piece = its;
                to = to_sheet(base + there) + base;
            }
            vec3 at = vec3(float(there.x) - p.x, -p.y, float(there.y) - p.z);
            int b = plan(atlas, corner, there + to, 0).b;
            if ((b & 48) != 0 && there != from_) {
                hidden += in_front(at + vec3(0.0, (b & 16) != 0 ? 0.0 : HEAD, 0.0), at + vec3(1.0, TOP, 1.0), g, wide);
            }
        }
        if (column == b || hidden >= 1.0) {
            break;
        }
    }
    return clamp(1.0 - hidden, 0.0, 1.0);
}

// One of them, as a place sees it: how much light it gives there, which way it is, what it is and the block it's in.
struct Shine {
    float much;
    vec3 g;
    int kind;
    int bits;
    ivec2 cell;
};

// `bits` says what it is and where, from the block `there`. The surface at `p` faces `n`.
Shine shine_of(int bits, int set, ivec2 there, vec3 p, vec3 n, float dark) {
    int kind = glow_kind(bits, set);
    vec2 ahead = AHEAD[bits >> 8 & 3];
    ivec2 cell = there + ivec2(bits >> 4 & 15, bits & 15) - 8;
    vec4 shape = GLOW_SHAPE[kind];
    vec3 g = vec3(vec2(cell) + 0.5 + ahead * shape.x, shape.y).xzy - p;
    float far = dot(g, g);
    float reach = GLOW_REACH[kind];
    vec3 way = g / sqrt(max(far, 1e-4));
    // what has a shade or stands free throws it all around, and a chandelier most of it down
    float leaves = kind == CHANDELIER ? 0.55 + 0.45 * way.y : kind >= SCONCE && kind < OVEN ? 1.0 : max(-dot(way.xz, ahead), 0.0);
    float much = leaves * (0.12 + 0.88 * max(dot(n, way), 0.0)) * smoothstep(-0.12, 0.0, dot(n, way)) / (far + 0.20) * smoothstep(reach * reach, reach * reach * 0.3, far);
    // a sign's lamps, which are on when it's dark, count for more than its red
    return Shine(kind == 0 ? 0.0 : much * GLOW_POWER[kind] * (kind == SIGN ? 1.0 + 5.0 * dark : 1.0), g, kind, bits, cell);
}

// What falls in through a window straight from the sun outside, or from the lamp in the street. The window's middle is `g` from
// the surface that faces `n`.
vec3 falls_in(ivec2 cell, vec2 ahead, vec3 g, vec3 n, float dist, Now now) {
    float view = view_of(cell, ahead);
    int scene = scene_of(view);
    if (scene != HILLS && scene != STREET) {
        return vec3(0.0);
    }
    // the way to it: along the wall, up, and out
    vec3 to = scene == HILLS ? vec3(0.42 * (view > 0.31 ? 1.0 : -1.0), 0.78, 1.0) : vec3(0.10, 0.31, 1.0);
    vec2 side = vec2(ahead.y, -ahead.x);
    float far = -dot(g.xz, ahead);
    vec2 at = to.xy * far - vec2(dot(g.xz, side), g.y);
    float soft = 0.008 + 0.012 * max(far, 0.0);
    vec2 past = smoothstep(vec2(-soft), vec2(soft), vec2(0.35, 0.62) - abs(at));
    // the rail in the middle, and the blind
    float gets = past.x * past.y * (1.0 - 0.8 * smoothstep(0.030 + soft, 0.030 - soft, abs(at.y)) * min(0.03 / soft, 1.0));
    float one = hash(vec2(lamp_of(cell)) + 57.0);
    float low = WINDOW_HALF.y - blind_of(one);
    float open = 0.5 + 0.5 * cos(at.y / BLIND_EVERY * 6.2832) * smoothstep(0.075, 0.015, soft) * smoothstep(11.0, 4.0, dist);
    gets *= mix(1.0, (scene == HILLS ? 0.7 : 1.0) * open, smoothstep(-soft, soft, at.y - low));
    vec3 way = normalize(vec3(side * to.x - ahead * to.z, to.y).xzy);
    vec3 c = scene == HILLS ? vec3(8.0, 7.0, 5.2) : vec3(1.10, 0.60, 0.18);
    return c * gets * max(dot(n, way), 0.0) * step(0.0, far) * day_of(cell, scene, now);
}

// The same for a fan in a wall, whose blades cut it up as they go round. `at_block` is where in the world the fan is.
vec3 past_blades(ivec2 at_block, vec2 ahead, vec3 g, vec3 n, Now now) {
    float way_ = float(pick(at_block, 113u) & 255u) / 255.0;
    vec3 to = vec3(way_ - 0.5, 0.85 + 0.3 * way_, 1.0);
    vec2 side = vec2(ahead.y, -ahead.x);
    float far = -dot(g.xz, ahead);
    vec2 at = to.xy * far - vec2(dot(g.xz, side), g.y);
    if (far < 0.0 || length(at) > 0.6) {
        return vec3(0.0);
    }
    vec3 way = normalize(vec3(side * to.x + ahead * -to.z, to.y).xzy);
    return vec3(3.8, 4.3, 4.6) * past_fan(at_block, side, at, 0.010 + 0.014 * far, now.time) * max(dot(n, way), 0.0);
}

// All that shines on a place by itself: the light of what gives the most, and that of the next. `p` is from `base` and in the
// block `cell`, `lit` is how bright it already is and `dist` how far off.
Beam glow(sampler2D atlas, ivec2 corner, vec3 p, vec3 n, ivec2 base, ivec2 cell, int sets, float lit, float dist, out vec3 next, Now now) {
    Beam most = Beam(vec3(0.0), vec3(0.0), vec2(0.0), ivec2(0), 0.0);
    next = vec3(0.0);
    if (sets == 0) {
        return most;
    }
    ivec2 in_piece = (base + cell + SIDE * 2000000) % SIDE;
    vec2 inside = p.xz - vec2(cell);
    // the light of the next piece goes a little way into this one
    ivec2 edge = ivec2(in_piece.x < 3 ? -in_piece.x - 1 : in_piece.x > SIDE - 4 ? SIDE - in_piece.x : 0, in_piece.y < 3 ? -in_piece.y - 1 : in_piece.y > SIDE - 4 ? SIDE - in_piece.y : 0);
    // the two that give the most
    Shine first = Shine(0.0, vec3(0.0), 0, 0, ivec2(0));
    Shine second = first;
    for (int k = 0; k < 3; k++) {
        ivec2 off = k == 0 ? ivec2(0) : k == 1 ? ivec2(edge.x, 0) : ivec2(0, edge.y);
        ivec2 there = cell + off;
        int set = set_of(sets, base + there);
        if (set == 0 || k > 0 && off == ivec2(0)) {
            continue;
        }
        ivec2 on_sheet = (there + to_sheet(base + there) + base + SHEET * 4) % SHEET;
        ivec3 t = whole_texel(atlas, corner + glows_at(set) + on_sheet);
        if (t == ivec3(0)) {
            continue;
        }
        ivec3 u = whole_texel(atlas, corner + more_glows_at(set) + on_sheet);
        ivec4 four = ivec4(t.r << 4 | t.g >> 4, (t.g & 15) << 8 | t.b, u.r << 4 | u.g >> 4, (u.g & 15) << 8 | u.b);
        float fade = 1.0;
        if (k > 0) {
            float over = off.x < 0 ? inside.x - float(off.x) - 1.0 : off.x > 0 ? float(off.x) - inside.x : off.y < 0 ? inside.y - float(off.y) - 1.0 : float(off.y) - inside.y;
            fade = smoothstep(3.0, 1.0, over);
        }
        for (int j = 0; j < 4 && four[j] != 0; j++) {
            Shine s = shine_of(four[j], set, there, p, n, now.dark);
            s.much *= fade;
            if (s.much > first.much) {
                second = first;
                first = s;
            } else if (s.much > second.much) {
                second = s;
            }
        }
    }
    for (int k = 0; k < 2; k++) {
        Shine s = k == 0 ? first : second;
        if (s.much < 0.004 + 0.012 * lit) {
            break;
        }
        int kind = s.kind;
        vec3 light = kind == DAYLIGHT ? daylight(s.cell, AHEAD[s.bits >> 8 & 3], now) : kind >= SCONCE ? lamp_light(kind, s.cell, now) : kind == MONITOR ? screen_light(s.cell, now) : kind == SIGN ? vec3(1.0, 0.33, 0.25) / (1.0 + 5.0 * now.dark) : vec3(0.95, 1.0, 1.05) * still_on(lamp_of(s.cell), now.dark, now.time);
        vec4 shape = GLOW_SHAPE[kind];
        vec2 wide = vec2(shape.z * (kind == CHANDELIER || kind == TABLE_LAMP ? 1.0 : max(abs(dot(normalize(s.g.xz + 1e-4), AHEAD[s.bits >> 8 & 3])), 0.15)), shape.w);
        // it comes in gradually from where it's too little to see
        // what hangs right by a wall also shines along it
        float off = kind == SCONCE || kind == CAGE_LAMP ? 0.14 : 0.0;
        light *= s.much - 0.004 - 0.012 * lit;
        if (kind == DAYLIGHT) {
            light += falls_in(s.cell, AHEAD[s.bits >> 8 & 3], s.g, n, dist, now) * smoothstep(0.004 + 0.012 * lit, 0.03 + 0.012 * lit, s.much);
        }
        if (kind == SIGN && now.dark > 0.5) {
            light += from_battery(s.cell, AHEAD[s.bits >> 8 & 3], s.g, n, now) * smoothstep(0.004 + 0.012 * lit, 0.02 + 0.012 * lit, s.much);
        }
        if (kind == FAN) {
            light += past_blades(base + s.cell, AHEAD[s.bits >> 8 & 3], s.g, n, now) * smoothstep(0.004 + 0.012 * lit, 0.02 + 0.012 * lit, s.much);
        }
        light *= gets_there(atlas, corner, p + n * off, s.g - n * off, off > 0.0 ? min(wide, 0.10) : wide, base, s.cell);
        if (k == 0) {
            most = Beam(light, s.g, wide, s.cell, kind == MONITOR ? 0.95 : 0.0);
        } else {
            next = light;
        }
    }
    return most;
}
