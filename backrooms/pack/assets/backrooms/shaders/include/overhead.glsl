// What's over the ceiling where a tile is gone: the slab, a duct and pipes, with what light comes up through the hole.

// How far along a ray a pipe is, seen from its end, or a lot.
float to_pipe(vec2 from, vec2 way, vec2 middle, float r) {
    vec2 d = from - middle;
    float a = dot(way, way);
    float b = dot(d, way);
    float q = b * b - a * (dot(d, d) - r * r);
    return q > 0.0 && b < 0.0 ? (-b - sqrt(q)) / a : 1e6;
}

vec3 overhead(sampler2D atlas, ivec2 corner, vec3 p, vec3 eye, ivec2 base, ivec2 cell, vec3 light, Now now) {
    const float HIGH = 1.30;
    vec3 way = normalize(eye);
    way = mix(way, vec3(1e-4), lessThan(abs(way), vec3(1e-4)));
    float back = max((p.y - TOP) / way.y, 0.0);
    vec3 from = p - way * back;
    vec3 o = vec3(from.x - float(cell.x), 0.0, from.z - float(cell.y));
    vec3 w = way;
    vec3 middle = vec3(0.25, 0.0, 0.5);
    uint one = pick(base + cell, 67u);
    // they run along here or across
    if ((one & 1u) != 0u) {
        o = o.zyx;
        w = w.zyx;
        middle = middle.zyx;
    }
    float r = float(one >> 8u & 255u) / 255.0;

    float t = HIGH / w.y;
    vec3 n = vec3(0.0, -1.0, 0.0);
    int what = 0;
    // pipes: one in white lagging and a thin one of copper
    vec2 big = vec2(mix(-0.05, 0.75, r), 0.66);
    vec2 thin = vec2(big.x + (r > 0.5 ? -0.24 : 0.24), 0.48);
    float s = to_pipe(o.xy, w.xy, big, 0.115);
    if (s < t) {
        t = s;
        what = 1;
    }
    s = to_pipe(o.xy, w.xy, thin, 0.030);
    if (s < t) {
        t = s;
        what = 2;
    }
    if (what > 0) {
        n = vec3((o.xy + w.xy * t - (what == 1 ? big : thin)) / (what == 1 ? 0.115 : 0.030), 0.0);
    }
    // a duct across, over some
    if ((one & 6u) != 0u) {
        vec2 low = vec2(0.80, 0.10 + 0.5 * r);
        vec2 high = low + vec2(0.45, 0.62);
        vec2 a = (low - o.yz) / w.yz;
        vec2 b = (high - o.yz) / w.yz;
        vec2 near = min(a, b);
        vec2 far = max(a, b);
        s = max(near.x, near.y);
        if (s < min(far.x, far.y) && s > 0.0 && s < t) {
            t = s;
            what = 3;
            n = near.x > near.y ? vec3(0.0, -1.0, 0.0) : vec3(0.0, 0.0, -sign(w.z));
        }
    }

    vec3 at = o + w * t;
    vec3 rust = stain(atlas, corner, at.xz / 2.3 + r);
    vec3 fine = stain(atlas, corner, (at.xz + at.y) / 0.6 + r);
    vec3 color;
    if (what == 0) {
        // the slab was cast on steel with ribs
        float rib = abs(fract(at.x * 3.0) - 0.5);
        color = vec3(0.26, 0.25, 0.22) * (0.6 + 0.5 * rust.r) * (0.55 + 0.45 * smoothstep(0.18, 0.24, rib));
        n.x = 0.7 * (smoothstep(0.14, 0.18, rib) - smoothstep(0.24, 0.28, rib)) * sign(fract(at.x * 3.0) - 0.5);
        n = normalize(n);
    } else if (what == 1) {
        float band = abs(fract(at.z * 1.4 + r) - 0.5);
        color = mix(vec3(0.50, 0.47, 0.38), vec3(0.23, 0.17, 0.10), smoothstep(0.45, 0.75, rust.g)) * (0.85 + 0.3 * fine.b);
        color = mix(color, vec3(0.30, 0.30, 0.28), smoothstep(0.030, 0.024, band));
    } else if (what == 2) {
        color = mix(vec3(0.42, 0.20, 0.10), vec3(0.16, 0.24, 0.18), smoothstep(0.5, 0.7, fine.g));
    } else {
        float seam = abs(fract(at.x * 0.8 + r) - 0.5);
        color = vec3(0.36, 0.37, 0.36) * (0.75 + 0.5 * fine.r) * (1.0 - 0.5 * smoothstep(0.022, 0.016, seam));
        color = mix(color, vec3(0.20, 0.11, 0.05), smoothstep(0.62, 0.80, rust.b) * 0.7);
    }
    // the hole is the only window there is
    vec3 there = middle - at;
    float far = dot(there, there);
    vec3 toward = there / sqrt(max(far, 1e-4));
    float comes = max(dot(n, toward), 0.0) * max(-toward.y, 0.0) * 0.5 / (3.1416 * far + 0.5);
    vec3 seen = color * light * (0.020 + 2.3 * comes);
    vec3 facing = (one & 1u) != 0u ? n.zyx : n;
    return seen + color * camera_lamp(eye + way * (t - back), facing, now);
}
