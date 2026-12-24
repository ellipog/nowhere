// The windows, and what there is to see through them. None of it is there.

// How high the middle of a window is, and how deep it sits in the wall. tools/office.calx has the same.
const float WINDOW_MIDDLE = 1.55;
const float WINDOW_DEEP = 0.24;

// The front of a house, by how far it is from its middle and from the ground.
vec4 house(vec2 h, float one, float wide) {
    float x = abs(h.x);
    float roof = 3.1 + (4.3 - x) * 0.62;
    float there = clamp((roof - h.y) / wide + 0.5, 0.0, 1.0) * step(x, 4.6) * max(step(x, 3.9), step(3.0, h.y));
    vec3 c = mix(vec3(0.62, 0.60, 0.52), vec3(0.52, 0.56, 0.58), one);
    // boards, a roof with a white edge, two windows and a door
    c *= 0.93 + 0.07 * smoothstep(0.0, 0.3, fract(h.y * 5.0));
    c *= 1.0 - 0.40 * smoothstep(0.75, 0.25, roof - h.y) - 0.35 * smoothstep(0.35, 0.0, h.y);
    c = mix(c, vec3(0.70, 0.71, 0.70), step(roof - 0.28, h.y));
    c = mix(c, vec3(0.16, 0.15, 0.15), step(roof - 0.12, h.y));
    float chimney = square(h, vec2(-2.6, 3.0), vec2(-1.9, 5.7), wide) * (1.0 - there);
    c = mix(c, vec3(0.24, 0.115, 0.085), step(0.01, chimney));
    there = max(there, chimney);
    vec2 w = vec2(abs(h.x + 0.9) - 1.7, h.y - 1.7);
    float frame = square(w, vec2(-0.72, -0.72), vec2(0.72, 0.72), wide);
    float pane = square(w, vec2(-0.60, -0.60), vec2(0.60, 0.60), wide) * (1.0 - line_cover(abs(w.x), 0.04, wide)) * (1.0 - line_cover(abs(w.y), 0.04, wide));
    c = mix(mix(c, vec3(0.75), frame), vec3(0.055, 0.065, 0.075), pane);
    c = mix(c, vec3(0.20, 0.075, 0.05), square(h, vec2(2.6, 0.0), vec2(3.5, 2.1), wide));
    return vec4(c, there);
}

// What's out there. `a` is where one looks through the glass, along the wall and up, `s` how far that goes over and up for every
// block further away, `grain` how wide a pixel is at the glass and `more` what that is more for each block. `up` is noise.
vec3 outside(sampler2D atlas, ivec2 corner, int scene, float view, vec2 a, vec2 s, float grain, float more, Now now) {
    float ground = -0.35;
    // how far away the ground is that one sees there
    float down = s.y < -1e-3 ? (ground - a.y) / s.y : 1e4;
    float slot = hash(vec2(floor(now.time / 19.0 + view * 40.0), view * 91.0));
    if (scene == SUBURB) {
        vec3 haze = vec3(0.74, 0.78, 0.82);
        vec3 c = mix(haze, vec3(0.56, 0.66, 0.80), clamp(s.y * 1.1, 0.0, 1.0));
        for (int k = 1; k >= 0; k--) {
            // two rows of them, all the same
            float far = k == 0 ? 17.0 : 38.0;
            vec2 at = a + s * far - vec2(0.0, ground);
            float n = floor(at.x / 11.0 + 0.5 * float(k));
            vec4 h = house(vec2((fract(at.x / 11.0 + 0.5 * float(k)) - 0.5) * 11.0, at.y), hash(vec2(n, float(k))), grain + more * far);
            float hazy = 1.0 - exp(-far * 0.021);
            c = mix(c, mix(h.rgb, haze, hazy), at.y > 0.0 ? h.a : 0.0);
            // a hedge between them
            float hedge = 1.0 + 0.35 * stain(atlas, corner, vec2(at.x * 0.11, float(k) * 0.4)).b;
            float gap = smoothstep(4.7, 4.9, abs(fract(at.x / 11.0 + 0.5 * float(k)) - 0.5) * 11.0);
            c = mix(c, mix(vec3(0.045, 0.075, 0.030) * (0.6 + 0.9 * stain(atlas, corner, at * 0.37).g), haze, hazy), gap * clamp((hedge - at.y) / (grain + more * far) + 0.5, 0.0, 1.0) * step(0.0, at.y));
            float until = k == 0 ? 17.0 : 38.0;
            if (down < until) {
                float z = down;
                float w = (grain + more * z) * max(1.0, z / 2.0);
                vec2 g = vec2(a.x + s.x * z, z);
                vec3 grass = mix(vec3(0.055, 0.105, 0.030), vec3(0.105, 0.155, 0.050), stain(atlas, corner, g * 0.043).g);
                grass *= 0.88 + 0.24 * mix(stain(atlas, corner, g * 0.31).b, 0.5, clamp(w * 2.0, 0.0, 1.0));
                float road = line_cover(z - 9.0, 1.9, w);
                grass = mix(grass, vec3(0.34, 0.34, 0.33), line_cover(z - 9.0, 2.9, w));
                grass = mix(grass, vec3(0.115, 0.115, 0.12), road);
                grass = mix(grass, vec3(0.50, 0.48, 0.42), line_cover(z - 9.0, 0.07, w) * step(fract(g.x * 0.25), 0.55));
                c = mix(grass, haze, 1.0 - exp(-z * 0.021));
            }
        }
        // a pole on this side of the road, and the wires from it to the next, which hang a little
        vec2 at = a + s * 5.6 - vec2(0.0, ground);
        float x = (fract(at.x / 24.0 + view * 3.0) - 0.5) * 24.0;
        float w = grain + more * 5.6;
        float wire = at.y - 4.35 + 0.55 * (1.0 - (1.0 - abs(x) / 12.0) * (1.0 - abs(x) / 12.0));
        float dark = max(line_cover(wire, 0.012, w), max(line_cover(wire - 0.30, 0.012, w), 0.8 * line_cover(wire + 0.55, 0.022, w)));
        dark = max(dark, max(line_cover(x, 0.085, w) * step(at.y, 5.0) * step(0.0, at.y), square(vec2(x, at.y), vec2(-0.75, 4.42), vec2(0.75, 4.54), w)));
        c = mix(c, mix(vec3(0.075, 0.065, 0.055), haze, 0.10), dark);
        // someone in yellow on the other side of the road, for a while at a time
        vec2 q = (a + s * 12.6 - vec2(view * 240.0 - 120.0, ground)) / 1.9;
        q.x = (fract((a.x + s.x * 12.6) / 24.0 + view * 7.0) - 0.5) * 24.0 / 1.9;
        return mix(c, vec3(0.40, 0.33, 0.12), slot < 0.30 ? person(q, (grain + more * 12.6) / 1.9) : 0.0);
    }
    if (scene == HILLS) {
        // a day like on the computers

        vec3 c = mix(vec3(0.60, 0.78, 0.98), vec3(0.10, 0.28, 0.78), clamp(s.y * 1.5 + 0.12, 0.0, 1.0));
        vec2 drift = vec2(s.x, 1.6) / (max(s.y, 0.0) + 0.22) * 0.075 + vec2(now.time * 0.0004 + view, 0.3);
        float cloud = stain(atlas, corner, drift).g * 0.62 + stain(atlas, corner, drift * 2.7).b * 0.38;
        c = mix(c, vec3(1.08), 0.92 * smoothstep(0.47, 0.72, cloud) * smoothstep(-0.05, 0.10, s.y));
        for (int k = 1; k >= 0; k--) {
            float far = k == 0 ? 26.0 : 90.0;
            float x = (a.x + s.x * far) / far + view * 9.0;
            float up = a.y / far + s.y;
            float top = k == 0 ? 0.015 + 0.075 * sin(x * 1.25 + 0.6) + 0.02 * sin(x * 3.1) : 0.045 + 0.030 * sin(x * 1.9 + 2.0);
            float w = more * 1.5;
            float under = clamp((top - up) / w + 0.5, 0.0, 1.0);
            float noise = stain(atlas, corner, vec2(x * 0.21, up * 0.9)).g;
            vec3 green = mix(vec3(0.115, 0.30, 0.030), vec3(0.055, 0.165, 0.020), smoothstep(0.0, 0.35, top - up)) * (0.75 + 0.5 * noise);
            c = mix(c, k == 0 ? green : mix(green, vec3(0.30, 0.45, 0.60), 0.45), under);
        }
        return c * 1.05;
    }
    if (scene == BRICKS) {
        float z = 1.15;
        vec2 at = a + s * z;
        float w = grain + more * z;
        float row = floor(at.y / 0.078);
        vec2 b = vec2(fract(at.x / 0.235 + 0.5 * mod(row, 2.0)), fract(at.y / 0.078));
        float mortar = max(line_cover(min(b.x, 1.0 - b.x) * 0.235, 0.006, w), line_cover(min(b.y, 1.0 - b.y) * 0.078, 0.006, w));
        vec3 brick = mix(vec3(0.20, 0.072, 0.045), vec3(0.115, 0.050, 0.038), hash(vec2(floor(at.x / 0.235 + 0.5 * mod(row, 2.0)), row)));
        brick *= 0.7 + 0.6 * stain(atlas, corner, at * 0.4).g;
        vec3 c = mix(brick, vec3(0.17, 0.155, 0.135), mortar);
        // some light from far up, and one's own room on it
        return c * (0.10 + 0.55 * smoothstep(-0.5, 4.5, at.y));
    }
    if (scene == HALL) {
        // the same again, on the other side
        float up = s.y > 1e-3 ? (TOP - a.y) / s.y : 1e4;
        down = s.y < -1e-3 ? -a.y / s.y : 1e4;
        float far = 15.0 + 6.0 * hash(vec2(floor(a.x / 48.0 + s.x * 0.3), view));
        float z = min(min(up, down), far);
        vec2 at = a + s * z;
        vec3 c = z == up ? CEILING : z == down ? CARPET : PAPER * (0.9 + 0.1 * step(0.5, fract(at.x * 4.0)));
        float near = 0.0;
        if (z == up) {
            vec2 l = abs(vec2(fract(at.x / 5.0) - 0.5, fract(z / 4.0) - 0.5) * vec2(5.0, 4.0));
            near = 1.0 - smoothstep(0.0, 0.03 + more * z, max(l.x - 0.5, l.y - 0.25));
        }
        c = mix(c * (0.50 + 0.25 * cos(at.x * 1.2566) * cos(z * 1.5708)), vec3(1.05, 1.0, 0.78), near);
        for (int k = 1; k >= 0; k--) {
            float to = k == 0 ? 4.0 : 9.0;
            float x = a.x + s.x * to + view * 40.0 + 3.0 * float(k);
            if (z > to) {
                c = mix(c, PAPER * 0.42 * (k == 0 ? 1.0 : 0.85), line_cover((fract(x / 6.0) - 0.5) * 6.0, 0.5, grain + more * to));
            }
        }
        c = mix(c, vec3(0.40, 0.35, 0.17), 1.0 - exp(-z * 0.028));
        vec2 q = vec2((fract((a.x + s.x * 7.0) / 24.0 + view * 5.0) - 0.5) * 24.0, a.y + s.y * 7.0) / 1.9;
        // someone else at a window
        return mix(c, vec3(0.020, 0.016, 0.010), slot < 0.25 && z > 7.0 ? person(q, (grain + more * 7.0) / 1.9) : 0.0);
    }
    if (scene == STREET) {
        vec3 c = mix(vec3(0.012, 0.014, 0.020), vec3(0.004, 0.005, 0.010), clamp(s.y * 2.0, 0.0, 1.0));
        float x = (fract((a.x + s.x * 9.0) / 8.0 + view * 3.0) - 0.5) * 8.0;
        float y = a.y + s.y * 9.0 - ground;
        float w = grain + more * 9.0;
        if (down < 60.0) {
            float gx = (fract((a.x + s.x * down) / 8.0 + view * 3.0) - 0.5) * 8.0;
            float far = gx * gx + (down - 8.6) * (down - 8.6);
            float wet = stain(atlas, corner, vec2(gx, down) * 0.06).g;
            c += vec3(0.62, 0.36, 0.10) * (0.18 + 0.35 * wet) * exp(-far * 0.045) * exp(-down * 0.02);
        }
        // the lamp, its post, and the fog around it
        vec2 l = vec2(x - 0.75, y - 4.6);
        c = mix(c, vec3(0.010, 0.009, 0.009), max(line_cover(x, 0.06, w) * step(y, 4.8) * step(0.0, y), square(vec2(x, y), vec2(0.0, 4.68), vec2(1.0, 4.80), w)));
        c += vec3(1.0, 0.56, 0.18) * (0.10 / (0.35 + dot(l, l)) + 0.030 * exp(-abs(l.x) * 0.9 / (0.4 + max(-l.y, 0.0) * 0.35)) * step(l.y, 0.0) * smoothstep(5.2, 0.0, -l.y));
        c = mix(c, vec3(1.15, 0.80, 0.40), square(l, vec2(-0.26, -0.05), vec2(0.26, 0.06), w));
        return mix(c, vec3(0.006, 0.005, 0.005), slot < 0.45 && fract((a.x + s.x * 9.0) / 24.0 + view) < 0.34 ? 0.97 * person(vec2(x + 0.9, y) / 1.9, w / 1.9) : 0.0);
    }
    // nothing at all, that somebody walks through now and then
    vec3 c = vec3(0.98, 1.00, 1.03) * (0.88 + 0.16 * stain(atlas, corner, s * 0.05 + vec2(now.time * 0.0015, view)).r);
    float walk = fract(now.time / 47.0 + view) * 30.0 - 15.0;
    vec2 q = vec2((fract((a.x + s.x * 6.0) / 24.0) - 0.5) * 24.0 - walk, a.y + s.y * 6.0 - ground) / 1.9;
    return c * (1.0 - 0.13 * person(q, 0.10));
}

// A window in a wall that faces `ahead`, at the place `p` on that wall. `light` is what there is in the room, `grain` how wide a
// pixel is there, and `room` what the glass shows of what's in front of it. `dist` is how far off it all is.
vec3 through_window(sampler2D atlas, ivec2 corner, vec3 p, vec3 way, vec2 ahead, float dist, float grain, vec3 light, vec3 room, Now now) {
    vec2 side = vec2(ahead.y, -ahead.x);
    ivec2 cell = ivec2(floor(p.xz - ahead * 0.5));
    float in_ = max(-dot(way.xz, ahead), 0.02);
    vec2 s = vec2(dot(way.xz, side), way.y) / in_;
    // from the side of its piece, as nothing out there goes on past that
    float along = mod(dot(p.xz, side), float(SIDE));
    vec2 q = vec2(fract(along) - 0.5, p.y - WINDOW_MIDDLE);
    float more = grain / max(dist, 0.3);
    float view = view_of(cell, ahead);
    int scene = scene_of(view);
    vec3 day = daylight(cell, ahead, now);
    float one = hash(vec2(lamp_of(cell)) + 57.0);
    vec3 paint = vec3(0.60, 0.58, 0.51);

    // the sides of the hole it sits in
    vec2 deep = (WINDOW_HALF * sign(s) - q) / (abs(s) + 1e-4) * sign(s);
    float until = min(deep.x, deep.y);
    if (until < WINDOW_DEEP) {
        float u = until / WINDOW_DEEP;
        bool sill = deep.y < deep.x && s.y < 0.0;
        // the light falls in on it, most on the sill
        vec3 c = paint * (light * (0.95 - 0.45 * u) + day * u * (sill ? 0.75 : deep.y < deep.x ? 0.22 : 0.42));
        vec2 at = q + s * until;
        float dust = stain(atlas, corner, vec2(at.x + along, until * 2.0) * 0.6).g;
        return c * (sill ? 0.72 + 0.4 * dust : 1.0);
    }

    // on the glass
    vec2 g = q + s * WINDOW_DEEP;
    float w = grain + more * WINDOW_DEEP;
    vec2 rim = WINDOW_HALF - abs(g);
    float edge = min(rim.x, rim.y);
    vec3 c = outside(atlas, corner, scene, view, vec2(along, p.y) + s * WINDOW_DEEP, s, w, more, now) * day_of(cell, scene, now);
    if (now.dark > 0.5 && one > 0.62) {
        // and with the lamps out, who's that
        vec2 q = vec2(g.x + s.x * 0.55 + (one - 0.8) * 0.7, p.y + s.y * 0.8 + 0.30) / 1.9;
        c = mix(c, vec3(0.0004), smoothstep(0.5, 0.9, now.dark) * person(q, 0.02));
    }
    // it hasn't been washed, least of all in the corners
    float dirt = stain(atlas, corner, vec2(along, p.y) * vec2(0.37, 0.19) + s * 0.05 + one).g;
    float dirty = 0.05 + 0.30 * smoothstep(0.42, 0.80, dirt) + 0.40 * exp(-edge * 13.0) * dirt;
    c = mix(c, day * (scene == STREET ? 0.2 : 1.0) * vec3(0.42, 0.40, 0.33) + light * 0.045, dirty);
    c += room;

    // the blind, let down some way in most of them
    float blind = blind_of(one);
    vec2 b = q + s * 0.10;
    if (b.y > WINDOW_HALF.y - blind) {

        float w_ = grain + more * 0.10;
        float turned = one > 0.72 ? 0.9 : 0.25;
        // each covers as much as one sees of it
        float covers = clamp(abs(turned - s.y) * 0.80, 0.045, 1.0);
        float in_one = abs(fract(b.y / BLIND_EVERY) - 0.5);
        float cover = mix(line_cover(in_one * BLIND_EVERY, 0.5 * covers * BLIND_EVERY, max(w_, 1e-4)), covers, smoothstep(0.4, 1.2, w_ / BLIND_EVERY));
        // one of them hangs loose
        cover *= 1.0 - step(0.86, hash(vec2(floor(b.y / BLIND_EVERY), one))) * step(0.12, b.x * (one > 0.5 ? 1.0 : -1.0)) * 0.9;
        vec3 slat = vec3(0.56, 0.54, 0.46) * (light * (s.y < turned ? 0.62 : 0.85) + day * (0.10 + 0.22 * abs(turned)));
        // and the cords through them
        float cord = max(line_cover(abs(abs(b.x) - 0.24), 0.0035, w_), square(b, vec2(-0.40, WINDOW_HALF.y - blind - 0.0), vec2(0.40, WINDOW_HALF.y - blind + 0.022), w_));
        c = mix(c, slat, max(cover, cord * 0.9) * step(abs(b.x), 0.385));
    }

    // its frame: a border, and the rail in the middle where the upper half slides over the lower
    float frame = clamp((0.052 - edge) / w + 0.5, 0.0, 1.0);
    frame = max(frame, line_cover(g.y, 0.024, w));
    vec3 wood = paint * (light * 0.60 + day * (edge > 0.052 ? 0.10 : 0.16)) * (0.82 + 0.25 * dirt);
    wood *= 1.0 - 0.45 * line_cover(edge - 0.046, 0.005, w) - 0.4 * line_cover(g.y + 0.02, 0.005, w);
    return mix(c, wood, frame);
}
