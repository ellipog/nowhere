// What's left on the wallpaper by those who were there: a paler patch where a picture hung, tape, scuffs, and paper that came loose.
// It comes after hotel.glsl, which has cover().

// Every so many blocks of a wall there's room for one.
const float WEAR_EVERY = 4.0;

// How deep inside a rectangle something is.
float in_box(vec2 off, vec2 half_) {
    vec2 d = half_ - abs(off);
    return min(d.x, d.y);
}

// `u` is right along the wall and `y` up it, `wide` how much of it is in a pixel. `spot` is the open block before it on the sheet, `inside`
// where on that, and `n` the way the wall faces.
void worn(sampler2D atlas, ivec2 corner, inout Look look, float u, float y, float wide, float plane, float left, float soaked, ivec2 spot, vec2 inside, vec3 n, vec3 right) {
    float one = floor(u / WEAR_EVERY);
    vec2 id = vec2(one * 1.7 + 211.0, plane + 0.5);
    // Most walls are bare, and so is all of it for a good way at a time. The place is empty first of all
    float kind = hash(id);
    if (kind > 0.17 || hash(floor(vec2(u, plane) / 24.0) + 91.0) > 0.55) {
        return;
    }
    float r = hash(id + 13.0);
    float s = hash(id + 29.0);
    float t = hash(id + 41.0);
    bool loose = kind < 0.05;
    bool scuffed = kind > 0.12;
    float half_wide = loose ? 0.95 : scuffed ? 0.9 : 0.20 + 0.26 * s;
    // a length of paper is a block wide, so what's loose is one of those
    float middle = one * WEAR_EVERY + (loose ? floor(1.0 + 2.0 * r) + 0.5 : 1.0 + 2.0 * r);
    float off = u - middle;
    if (abs(off) > half_wide + 0.12) {
        return;
    }
    // it has to be on one wall from end to end
    ivec2 back = ivec2(floor(n.xz + 0.5));
    for (int k = -1; k <= 1; k += 2) {
        ivec2 end = spot + ivec2(floor(inside + right.xz * (float(k) * half_wide - off)));
        if (is_wall(atlas, corner, end) || !is_wall(atlas, corner, end - back)) {
            return;
        }
    }
    vec3 small = stain(atlas, corner, vec2(u, -y) / 0.9 + vec2(t, s));
    if (loose) {
        if (soaked > 0.5) {
            return;
        }
        // it let go at a corner by the ceiling and folds down over itself, along a line through `fold`
        float a = (t < 0.5 ? -1.0 : 1.0) * (0.25 + 0.60 * r);
        vec2 up = vec2(-sin(a), cos(a));
        vec2 q = vec2(off, y - (TOP - 0.10 - 0.55 * s));
        // not quite a straight one
        float d = dot(q, up) + 0.012 * sin(dot(q, vec2(up.y, -up.x)) * 9.0 + 20.0 * t);
        float dust = stain(atlas, corner, vec2(u, -y) / 2.3 + vec2(s, t)).r;
        float grain_ = stain(atlas, corner, vec2(u, -y) / 0.45 + t).r;
        if (d > 0.0) {
            // the plaster, with what's left of the glue, and lighter bits of paper that stayed on it
            float edge = 0.5 - abs(off) - 0.018 * grain_;
            float on = cover(edge, wide);
            vec3 bare_ = vec3(0.45, 0.37, 0.225) * (0.72 + 0.36 * dust + 0.20 * grain_);
            bare_ = mix(bare_, look.color * 1.05, smoothstep(0.60, 0.66, dust * 0.7 + grain_ * 0.35) * 0.8);
            // the paper next to it stands out a little, and the fold keeps the light off
            bare_ *= 1.0 - 0.40 * exp(-max(edge, 0.0) * 45.0) - 0.45 * exp(-d * 13.0);
            look.color = mix(look.color, bare_, on);
            look.n = normalize(mix(look.n, n, on * 0.5));
        } else {
            // where this was before it folded
            vec2 was = q - up * d * 2.12;
            float in_ = min(0.5 - abs(was.x), TOP - (y + was.y - q.y)) - 0.014 * grain_;
            float on = cover(in_, wide);
            // the back of it, browner where the glue is, and it bulges where it turns
            vec3 back_ = vec3(0.50, 0.425, 0.265) * (0.80 + 0.24 * dust + 0.10 * grain_);
            float turn = exp(d * 11.0);
            vec3 out_ = right * up.x + vec3(0.0, up.y, 0.0);
            vec3 lean = out_ * (0.80 * turn - 0.30 * exp(-max(in_, 0.0) * 9.0)) + right * 0.16 * sin(was.x * 6.0 + 6.0 * t);
            back_ *= 1.0 + 0.16 * turn - 0.20 * exp(-max(in_, 0.0) * 16.0);
            // the shade it throws on the wall, more below it
            float under_ = in_ + 0.05 * dot(q - was, vec2(0.0, 1.0));
            look.color *= 1.0 - 0.45 * exp(-max(-under_, 0.0) * 15.0) * (1.0 - on) * step(d, 0.0);
            look.color = mix(look.color, back_, on);
            look.n = normalize(mix(look.n, n + lean, on));
            look.bump = mix(look.bump, 1.0, on);
        }
        return;
    }
    if (scuffed) {
        // the backs of chairs, and what was pushed along
        float high = 0.66 + 0.30 * s;
        float fade = smoothstep(half_wide, half_wide * 0.4, abs(off));
        float rubbed = smoothstep(0.42, 0.75, stain(atlas, corner, vec2(u / 1.6 + r, y * 7.0 + t)).b) * exp(-pow((y - high) / 0.055, 2.0));
        float streak = 0.0;
        for (int k = 0; k < 3; k++) {
            float a = hash(id + 61.0 + float(k) * 7.0);
            float b = hash(id + 67.0 + float(k) * 11.0);
            float at = high + (a - 0.5) * 0.26 + off * (b - 0.5) * 0.10 + 0.010 * sin(off * 7.0 + a * 20.0);
            float ends = smoothstep(0.0, 0.10, 0.18 + 0.45 * b - abs(off - (a - 0.5) * 0.7));
            streak = max(streak, line_cover(y - at, 0.0045 + 0.006 * a, max(wide, 0.002)) * ends * smoothstep(0.30, 0.60, small.g + 0.25 * b));
        }
        look.color = mostly(look.color, vec3(0.50, 0.42, 0.30), rubbed * fade * 0.9);
        look.color = mix(look.color, vec3(0.060, 0.050, 0.038), streak * 0.62);
        return;
    }
    // where something hung or was stuck
    bool taped = kind > 0.095;
    vec2 half_ = taped ? vec2(0.15 + 0.10 * s, 0.20 + 0.10 * t) : vec2(half_wide, mix(0.16, 0.36, t));
    vec2 q = vec2(off, y - (taped ? 1.62 : 1.72) - 0.16 * (r - 0.5));
    // some never hung straight
    float tilt = (hash(id + 53.0) - 0.5) * 0.05;
    q += vec2(-q.y, q.x) * tilt;
    float deep = in_box(q, half_);
    float on = cover(deep, max(wide, 0.012));
    // the paper there kept its colour
    float kept = on * (taped ? 0.30 : 0.55 + 0.45 * left);
    look.color = mix(look.color, look.color * vec3(1.16, 1.20, 1.34) + vec3(0.012, 0.012, 0.010), kept);
    if (!taped) {
        // dust along where its frame was, more under it
        float rim = exp(-abs(deep) * 48.0) * (0.55 + 0.45 * smoothstep(half_.y, -half_.y, q.y));
        look.color = mostly(look.color, vec3(0.50, 0.44, 0.33), rim * (0.55 + 0.35 * left));
        // and its nail, which pulled a little plaster out in some
        vec2 nail = q - vec2(0.0, half_.y - 0.05);
        float hole = cover(0.013 + 0.010 * step(0.6, s) - length(nail) - 0.006 * small.g, max(wide, 0.003));
        look.color = mix(look.color, s > 0.6 ? vec3(0.42, 0.39, 0.32) : vec3(0.05, 0.045, 0.04), hole);
        look.color *= 1.0 - 0.35 * cover(0.007 - abs(nail.x), max(wide, 0.003)) * smoothstep(-0.075, -0.01, nail.y) * step(nail.y, 0.0);
    } else {
        for (int k = 0; k < 4; k++) {
            if (hash(id + 71.0 + float(k) * 5.0) < 0.25) {
                continue;
            }
            vec2 c = vec2((k & 1) == 0 ? -1.0 : 1.0, (k & 2) == 0 ? -1.0 : 1.0);
            vec2 d = (q - c * half_) * c;
            // across the corner
            vec2 e = vec2(d.x + d.y, d.x - d.y) * 0.7071;
            float tape = cover(in_box(e, vec2(0.017, 0.045)) - 0.004 * small.r, max(wide, 0.003));
            look.color = mix(look.color, vec3(0.50, 0.36, 0.13) * (0.85 + 0.3 * small.g), tape * 0.80);
        }
    }
}
