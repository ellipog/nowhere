// What's on the computers' screens. The programs are in tools/programs.calx, which writes down every letter they show and what
// of it is there at each tenth of a second. Some have a picture behind the letters, which is drawn here.

// The screen as something in a room sees it, and the room as the screen does.
struct Glass {
    // Where on it, from 0 to 1 to the right and down, and how much of its width a pixel has.
    vec2 q;
    float wide;
    // Where that is, the block that's from, and the one who looks at it.
    vec3 p;
    ivec2 base;
    vec3 you;
    // Which way it faces.
    vec3 n;
    // Tells it from others.
    float one;
};

ivec3 written(sampler2D atlas, ivec2 corner, ivec2 at) {
    return ivec3(texelFetch(atlas, corner + PROGRAM_SHEET + at, 0).rgb * 255.0 + 0.5);
}

// The colours a program has, as light.
vec3 pigment(int c) {
    const vec3 ALL[16] = vec3[16](vec3(0.004), vec3(0.010, 0.022, 0.30), vec3(0.01, 0.30, 0.05), vec3(0.01, 0.30, 0.34), vec3(0.36, 0.02, 0.015), vec3(0.32, 0.02, 0.30), vec3(0.34, 0.15, 0.01), vec3(0.46, 0.48, 0.50),
                                  vec3(0.10, 0.10, 0.11), vec3(0.09, 0.14, 1.05), vec3(0.10, 1.05, 0.24), vec3(0.12, 1.0, 1.10), vec3(1.20, 0.13, 0.09), vec3(1.05, 0.14, 1.0), vec3(1.20, 1.0, 0.14), vec3(1.15, 1.18, 1.22));
    return ALL[c & 15];
}

// How much of a pixel a letter covers. `at` is in dots from its corner, and a pixel has this many of them.
float dots(sampler2D atlas, ivec2 corner, int code, vec2 at, float each) {
    ivec2 from = ivec2(code % 32 * 6, code / 32 * 10);
    if (each > 2.4) {
        return float(written(atlas, corner, from).g) / 255.0;
    }
    float soft = clamp(each, 0.45, 1.0);
    float sum = 0.0;
    int n = each > 0.7 ? 4 : 1;
    for (int k = 0; k < n; k++) {
        vec2 q = at + (n == 1 ? vec2(0.0) : (vec2(float(k & 1), float(k >> 1)) - 0.5) * each * 0.5) - 0.5;
        vec2 i = floor(q);
        vec2 f = clamp((q - i - 0.5) / soft + 0.5, 0.0, 1.0);
        ivec2 a = from + clamp(ivec2(i), ivec2(0), ivec2(5, 9));
        ivec2 b = from + clamp(ivec2(i) + 1, ivec2(0), ivec2(5, 9));
        float top = mix(float(written(atlas, corner, a).r), float(written(atlas, corner, ivec2(b.x, a.y)).r), f.x);
        float low = mix(float(written(atlas, corner, ivec2(a.x, b.y)).r), float(written(atlas, corner, b).r), f.x);
        sum += mix(top, low, f.y);
    }
    return mix(sum / float(n), float(written(atlas, corner, from).g), smoothstep(1.4, 2.4, each)) / 255.0;
}

// The digit in a number that has so many after it.
int digit(int number, int after) {
    for (int i = 0; i < after; i++) {
        number /= 10;
    }
    return 48 + number % 10;
}

// What a letter is that changes by itself.
int alive_letter(ivec3 letter, ivec2 cell, Glass g, float t, float done, float time) {
    int live = letter.b;
    if (live == 1 || live == 2) {
        int v = int(hash(vec2(cell) * 3.7 + floor(t * (2.0 + 5.0 * hash(vec2(cell)))) * 1.31) * (live == 1 ? 10.0 : 16.0));
        return v < 10 ? 48 + v : 55 + v;
    }
    if (live < 9) {
        // the camcorder's time
        int s = int(time) + 11827;
        int part = (live - 3) / 2;
        int v = part == 0 ? s / 3600 % 24 : part == 1 ? s / 60 % 60 : s % 60;
        return digit(v, (live - 3) % 2 == 0 ? 1 : 0);
    }
    if (live == 9) {
        return fract(t * 0.9) < 0.6 ? letter.r : 32;
    }
    if (live == 10) {
        return int[4](124, 47, 45, 92)[int(t * 8.0) & 3];
    }
    if (live == 11) {
        // bars that wander up and down
        float x = float(cell.x) * 0.31 + t * 0.7;
        float v = 0.5 + 0.28 * sin(x * 1.7 + float(cell.y)) + 0.22 * sin(x * 4.1 + 1.3) + 0.25 * (hash(vec2(float(cell.x) + floor(t * 2.5), float(cell.y))) - 0.5);
        return 24 + int(clamp(v, 0.0, 0.99) * 6.0);
    }
    if (live < 15) {
        return digit(int(done * 100.0), 14 - live);
    }
    if (live < 18) {
        return digit(int(length(g.p - g.you)), 17 - live);
    }
    ivec2 block = abs(g.base + ivec2(floor(g.p.xz)));
    return live < 23 ? digit(block.x, 22 - live) : digit(block.y, 27 - live);
}

// ---- pictures behind the letters. What they give is light, and how much of it there is

float disc(vec2 at, float size, float soft) {
    return clamp((size - length(at)) / soft + 0.5, 0.0, 1.0);
}

float line(float off, float thick, float soft) {
    return clamp((thick - abs(off)) / soft + 0.5, 0.0, 1.0);
}

// The floor around the one who's looking, from above and north up. Something else is on it too.
vec4 the_map(sampler2D atlas, ivec2 corner, Glass g, float t, Now now) {
    if (g.q.y < 1.0 / 17.0 || g.q.y > 15.0 / 17.0) {
        return vec4(0.0);
    }
    vec2 across = vec2(44.0, 44.0 / 1.48);
    vec2 at = g.you.xz + (g.q - vec2(0.5, 8.0 / 17.0)) * across;
    float soft = g.wide * across.x * 1.2;
    ivec2 cell = ivec2(floor(at));
    vec2 in_ = at - vec2(cell);
    int thing = plan(atlas, corner, cell + to_sheet(g.base + cell) + g.base, 0).b;
    float edge = min(min(in_.x, 1.0 - in_.x), min(in_.y, 1.0 - in_.y));
    float c = (thing & 16) != 0 ? 0.55 - 0.25 * smoothstep(0.10 + soft, 0.10, edge) : (thing & 32) != 0 ? 0.13 : 0.02;
    if ((thing & 15) != 0 && (thing & 16) == 0) {
        c += 0.16 * lamp_on(thing & 15, lamp_of(cell), now) * smoothstep(0.40, 0.10, abs(in_.x - 0.25)) * smoothstep(0.5, 0.4, abs(in_.y - 0.5));
    }
    // a sweep goes around
    vec2 from = at - g.you.xz;
    float turn = fract(atan(from.y, from.x) / 6.2831853 - t * 0.16);
    c *= 0.62 + 0.75 * pow(turn, 5.0);
    // you, and which way you look
    float way = dot(normalize(from + 1e-4), normalize(now.ahead.xz + 1e-5));
    c += 0.30 * smoothstep(0.80, 0.86, way) * smoothstep(6.0, 0.5, length(from));
    c = max(c, 1.35 * disc(from, 0.55, soft + 0.05));
    // The other one is somewhere else each time the sweep comes by, and nearer
    float round_ = floor(t * 0.16);
    float left = 1.0 - fract(t / 60.0);
    float a = 6.2831853 * hash(vec2(round_, g.one * 91.0));
    vec2 there = floor(g.you.xz + vec2(cos(a), sin(a)) * (2.0 + 15.0 * left)) + 0.5;
    ivec2 its = ivec2(floor(there));
    if (!is_wall(atlas, corner, its + to_sheet(g.base + its) + g.base)) {
        float seen = 1.0 - fract(t * 0.16 - a / 6.2831853);
        c = max(c, 1.5 * seen * disc(at - there, 0.62, soft + 0.05));
    }
    return vec4(vec3(c), 1.0);
}

// Somebody who stands at `at` and faces `ahead`: how far along a ray they are, and how light what it meets of them is. Their
// arms and legs swing by `swing`. They either hold a camera, as whoever is here does, or have nothing in their eyes.
vec2 somebody(vec3 from, vec3 r, vec2 at, vec2 ahead, float swing, bool films) {
    // a pixel of somebody's skin
    const float DOT = 0.9375 / 16.0;
    const vec3 LOW[7] = vec3[7](vec3(-4.0, 24.0, -4.0), vec3(-4.0, 12.0, -2.0), vec3(4.0, 12.0, -2.0), vec3(-8.0, 12.0, -2.0), vec3(0.0, 0.0, -2.0), vec3(-4.0, 0.0, -2.0), vec3(3.0, 22.0, 8.0));
    const vec3 HIGH[7] = vec3[7](vec3(4.0, 32.0, 4.0), vec3(4.0, 24.0, 2.0), vec3(8.0, 24.0, 2.0), vec3(-4.0, 24.0, 2.0), vec3(4.0, 12.0, 2.0), vec3(0.0, 12.0, 2.0), vec3(7.0, 27.0, 17.0));
    ahead = normalize(ahead + vec2(1e-5, 0.0));
    vec2 right = vec2(-ahead.y, ahead.x);
    vec2 off = from.xz - at;
    vec3 o = vec3(dot(off, right), from.y, dot(off, ahead)) / DOT;
    vec3 w = vec3(dot(r.xz, right), r.y, dot(r.xz, ahead)) / DOT;
    // nowhere near them
    float s = max(-dot(o.xz, w.xz) / dot(w.xz, w.xz), 0.0);
    if (length(o.xz + w.xz * s) > 18.0) {
        return vec2(1e6, 0.0);
    }
    vec2 found = vec2(1e6, 0.0);
    for (int i = 0; i < (films ? 7 : 6); i++) {
        float a = i == 2 && films ? 1.45 : i == 2 || i == 5 ? swing : i == 3 || i == 4 ? -swing : 0.0;
        float pivot = i < 4 ? 22.0 : 12.0;
        mat2 turn = mat2(cos(a), sin(a), -sin(a), cos(a));
        vec3 p = o;
        vec3 d = w;
        p.yz = turn * (p.yz - vec2(pivot, 0.0)) + vec2(pivot, 0.0);
        d.yz = turn * d.yz;
        d = mix(d, vec3(1e-4), lessThan(abs(d), vec3(1e-4)));
        float far = to_box(p, 1.0 / d, LOW[i], HIGH[i]);
        if (far >= found.x) {
            continue;
        }
        vec3 n = side_of(p, 1.0 / d, LOW[i], HIGH[i]);
        vec3 hit = p + d * far - n * 0.01;
        ivec3 dot_ = ivec3(floor(hit - LOW[i]));
        // the shirt, the trousers and the shoes, the sleeves and the hands
        float tone = i == 1 ? 0.21 : i > 5 ? 0.05 : i > 3 ? (dot_.y < 2 ? 0.22 : 0.13) : dot_.y > 7 ? 0.21 : 0.44;
        if (i == 0) {
            int down = 7 - dot_.y;
            tone = down < 2 || down < 4 && abs(n.x) > 0.5 || down < 6 && n.z < -0.5 ? 0.07 : 0.46;
            if (n.z > 0.5) {
                int side = min(dot_.x, 7 - dot_.x);
                if (down == 4 && side > 0 && side < 3) {
                    tone = !films ? 3.0 : side == 1 ? 0.80 : 0.06;
                } else if (down == 5 && side == 3) {
                    tone = 0.36;
                } else if (down == 6 && side > 1) {
                    tone = 0.20;
                }
            }
        }
        tone *= 0.88 + 0.24 * hash(vec2(dot_.xy) + vec2(float(dot_.z) * 9.0, float(i) * 31.0));
        tone *= abs(n.y) > 0.5 ? (n.y > 0.0 ? 1.15 : 0.45) : abs(n.z) > 0.5 ? 0.85 : 0.62;
        found = vec2(far, tone);
    }
    return found;
}

// Whether something can be at a place, and not in a wall.
bool open_at(sampler2D atlas, ivec2 corner, ivec2 base, vec2 at) {
    ivec2 cell = ivec2(floor(at));
    return !is_wall(atlas, corner, cell + to_sheet(base + cell) + base);
}

float light_at(sampler2D atlas, ivec2 corner, ivec2 base, vec2 at, Now now) {
    return flat_light(atlas, corner, at + vec2(to_sheet(base + ivec2(floor(at))) + base), false, now).g;
}

// What a camera under the ceiling sees. The first is behind whoever sits here, and the others are somewhere else.
vec4 the_camera(sampler2D atlas, ivec2 corner, Glass g, float t, Now now) {
    vec2 q = (floor(g.q * vec2(230.0, 156.0)) + 0.5) / vec2(230.0, 156.0);
    float into = mod(t, 34.0);
    int which = into < 10.0 ? 0 : into < 17.0 ? 1 : into < 27.0 ? 0 : 2;
    float since = which == 1 ? into - 10.0 : which == 2 ? into - 27.0 : into < 10.0 ? into : into - 17.0;
    vec3 from;
    vec3 to;
    if (which == 0) {
        // it's always behind them, however they turn
        vec2 off = g.you.xz - g.p.xz;
        vec2 out_ = off / max(length(off), 0.1);
        vec2 at = g.p.xz + out_ * min(length(off), 4.0);
        to = vec3(at.x, 1.05, at.y);
        vec2 aside = vec2(-out_.y, out_.x);
        out_ = normalize(out_ + aside * (open_at(atlas, corner, g.base, at + (out_ + aside) * 1.2) ? 0.45 : -0.45));
        for (int i = 0; i < 6 && open_at(atlas, corner, g.base, at + out_ * 0.7); i++) {
            at += out_ * 0.45;
        }
        from = vec3(at.x, TOP - 0.22, at.y);
    } else {
        // any place that isn't a wall, and the way that's the longest from there
        vec2 at = floor(g.p.xz);
        for (int i = 0; i < 8; i++) {
            vec2 r = vec2(hash(vec2(float(i * 3 + which * 40), g.one * 71.0)), hash(vec2(float(i * 5 + which * 40) + 9.0, g.one * 37.0)));
            at = floor(g.p.xz) + floor((r - 0.5) * 44.0) + 0.5;
            if (open_at(atlas, corner, g.base, at)) {
                break;
            }
        }
        int most = -1;
        vec2 way = vec2(1.0, 0.0);
        for (int k = 0; k < 4; k++) {
            vec2 go = k == 0 ? vec2(1.0, 0.25) : k == 1 ? vec2(-0.25, 1.0) : k == 2 ? vec2(-1.0, -0.25) : vec2(0.25, -1.0);
            int far = 0;
            while (far < 9 && open_at(atlas, corner, g.base, at + go * float(far + 1))) {
                far++;
            }
            if (far > most) {
                most = far;
                way = go;
            }
        }
        from = vec3(at.x, TOP - 0.22, at.y);
        float a = 0.22 * sin(t * 0.33);
        way = normalize(way);
        to = from + vec3(way.x * cos(a) - way.y * sin(a), -0.38, way.x * sin(a) + way.y * cos(a));
    }
    vec3 ahead = normalize(to - from + vec3(1e-3, 0.0, 0.0));
    vec3 right = normalize(vec3(-ahead.z, 0.0, ahead.x));
    vec3 up = cross(right, ahead);
    vec2 s = (q - 0.5) * vec2(1.48, -1.0);
    s *= 1.0 + 0.35 * dot(s, s);
    vec3 r = normalize(ahead + (which == 0 ? 1.15 : 1.35) * (s.x * right + s.y * up));
    vec3 faces;
    vec4 there = traced(atlas, corner, from, g.base, from - g.you, r, 0.05, now, faces);
    float c = dot(there.rgb, vec3(0.30, 0.59, 0.11)) * 1.9;
    vec2 you = somebody(from, r, g.you.xz, now.ahead.xz, 0.07 * sin(t * 1.3), true);
    if (you.x < there.w) {
        there.w = you.x;
        c = you.y * 2.2 * light_at(atlas, corner, g.base, g.you.xz, now);
    } else if (abs(from.y + r.y * there.w) < 0.02) {
        // they have a shadow too
        c *= mix(0.35, 1.0, smoothstep(0.12, 0.60, length(from.xz + r.xz * there.w - g.you.xz)));
    }
    // now and then somebody else is there for a moment, and looks up
    if (which != 0 && hash(vec2(floor(t * 1.3), g.one * 19.0)) < 0.16) {
        vec2 at = from.xz + normalize(ahead.xz) * 3.4;
        vec2 other = somebody(from, r, at, from.xz - at, 0.0, false);
        if (other.x < there.w) {
            c = other.y > 1.5 ? 4.0 : other.y * 1.3 * light_at(atlas, corner, g.base, at, now);
        }
    }
    c = c * c / (0.28 + c);
    float frame = floor(t * 25.0);
    c += (hash(floor(q * vec2(230.0, 156.0)) + frame * vec2(3.1, 7.7)) - 0.5) * (0.06 + 0.25 * now.dark);
    // it rolls as it changes to the next
    c = mix(hash(floor(q * vec2(60.0, 156.0)) + frame), c, smoothstep(0.05, 0.30, since));
    c *= 1.0 - 0.8 * dot(g.q - 0.5, g.q - 0.5);
    return vec4(vec3(max(c, 0.0)) * vec3(0.92, 1.0, 0.98), 1.0);
}

// Blocks that get moved to where they belong.
vec4 the_blocks(Glass g, float done, float t) {
    vec2 at = g.q * vec2(40.0, 17.0) - vec2(1.0, 1.5);
    if (at.x < 0.0 || at.y < 0.0 || at.x >= 38.0 || at.y >= 11.0) {
        return vec4(0.0);
    }
    vec2 cell = floor(at);
    vec2 in_ = abs(at - cell - 0.5);
    float n = cell.y * 38.0 + cell.x;
    float head = done * 418.0;
    float r = hash(cell + floor(g.one * 100.0));
    int c = n < head ? 11 : r < 0.62 ? 3 : 8;
    if (r > 0.975) {
        c = 12;
    } else if (n >= floor(head) && n < head + 3.0) {
        c = fract(t * 3.0) < 0.5 ? 14 : 15;
    } else if (n > head + 3.0 && abs(n - floor(head + 4.0 + hash(vec2(floor(t * 1.5), 3.0)) * (418.0 - head))) < 1.0) {
        c = 14;
    }
    float soft = g.wide * 60.0;
    float much = clamp((0.40 - max(in_.x, in_.y)) / soft + 0.5, 0.0, 1.0) * smoothstep(1.2, 0.5, soft) + 0.64 * smoothstep(0.5, 1.2, soft);
    return vec4(pigment(c), much);
}

float there_and_back(float t) {
    return abs(fract(t * 0.5) * 2.0 - 1.0);
}

// Nobody plays, and nobody wins.
vec4 the_game(Glass g, float t) {
    vec2 at = g.q * vec2(1.48, 1.0);
    vec2 ball = vec2(0.10 + 1.28 * there_and_back(t * 0.55), 0.04 + 0.92 * there_and_back(t * 0.83 + 0.3));
    float soft = g.wide * 1.48;
    float c = clamp((0.016 - max(abs(at.x - ball.x), abs(at.y - ball.y))) / soft + 0.5, 0.0, 1.0);
    c += 0.5 * line(at.x - 0.74, 0.004, soft) * step(0.5, fract(at.y * 14.0));
    for (int i = 0; i < 2; i++) {
        float x = i == 0 ? 0.075 : 1.405;
        // it only looks at the ball when that comes near
        float care = smoothstep(0.9, 0.3, abs(ball.x - x));
        float y = mix(0.5 + 0.2 * sin(t * 0.7 + float(i) * 2.0), ball.y, care);
        c += clamp((0.010 - abs(at.x - x)) / soft + 0.5, 0.0, 1.0) * clamp((0.085 - abs(at.y - y)) / soft + 0.5, 0.0, 1.0);
    }
    return vec4(vec3(min(c, 1.0)) * 1.1, 1.0);
}

float beat(float t) {
    float a = fract(t);
    return 0.10 * exp(-pow((a - 0.18) * 26.0, 2.0)) - 0.12 * exp(-pow((a - 0.285) * 80.0, 2.0)) + exp(-pow((a - 0.31) * 75.0, 2.0)) - 0.28 * exp(-pow((a - 0.34) * 70.0, 2.0)) + 0.20 * exp(-pow((a - 0.55) * 14.0, 2.0));
}

// How somebody is, who isn't there.
vec4 the_heart(Glass g, float t) {
    vec2 at = vec2(g.q.x * 40.0 / 31.0, (g.q.y * 17.0 - 2.0) / 12.6);
    if (at.x > 1.0 || at.y < 0.0 || at.y > 1.0) {
        return vec4(0.0);
    }
    int row = int(at.y * 3.0);
    float y = 1.0 - fract(at.y * 3.0);
    float sweep = fract(t / 4.6);
    float when = t - 4.6 * (at.x < sweep ? sweep - at.x : 1.0 + sweep - at.x);
    float e = max(g.wide * 1.3, 0.003);
    float low = 9.0;
    float high = -9.0;
    for (int i = -1; i <= 1; i++) {
        float s = when + float(i) * e * 2.3;
        float v = row == 0 ? 0.25 + 0.62 * beat(s * 1.05) : row == 1 ? 0.25 + 0.5 * pow(0.5 + 0.5 * sin(s * 6.6), 2.0) * (0.8 + 0.2 * sin(s * 6.6 + 1.0)) : 0.5 + 0.25 * sin(s * 1.6);
        low = min(low, v);
        high = max(high, v);
    }
    float thick = max(g.wide * 4.0, 0.016);
    float c = smoothstep(thick, 0.0, max(max(low - y, y - high), 0.0));
    c *= smoothstep(0.0, 0.05, at.x < sweep ? 1.0 : at.x - sweep - 0.03) * (at.x < sweep ? 0.35 + 0.65 * smoothstep(0.7, 0.0, sweep - at.x) : 0.35);
    float grid = 0.06 * max(line(fract(at.x * 12.0) - 0.5, 0.02, g.wide * 16.0), line(fract(at.y * 12.0) - 0.5, 0.03, g.wide * 16.0));
    return vec4(pigment(row == 0 ? 10 : row == 1 ? 11 : 14) * c + vec3(0.1, 0.5, 0.3) * grid, 1.0);
}

// A hall in lines that goes on and on. Somebody stands in it, and it goes on towards them.
// A part of somebody as four lines, with nothing to see through it.
float part_of(float c, vec2 at, vec2 low, vec2 high, float soft) {
    vec2 d = max(low - at, at - high);
    float off = max(d.x, d.y);
    return mix(c * clamp(off / soft + 0.5, 0.0, 1.0), 1.2, line(abs(off), 0.28, soft));
}

vec4 the_hall(Glass g, float t) {
    vec2 s = (g.q - 0.5) * vec2(1.48, 1.0);
    s += 0.02 * vec2(sin(t * 1.9), abs(cos(t * 1.9)));
    vec2 a = abs(s) / vec2(0.62, 0.42);
    float near = max(max(a.x, a.y), 0.02);
    float far = 1.0 / near;
    float soft = g.wide * 1.3;
    float c = 0.0;
    float left = 1.0 - fract(t / 60.0);
    // edges, and a frame every so often
    c = max(c, line((a.x - a.y) * 0.45, 0.0025, soft));
    float along = far * 1.6 + t * 1.3;
    float each = max(4.8 * far * far * g.wide, 1e-4);
    if (each < 0.7) {
        c = max(c, clamp((0.03 - abs(fract(along * 0.25) - 0.5) * 4.0) / each + 0.5, 0.0, 1.0) * 0.8);
        // doors
        float d = fract(along * 0.25 + 0.5) * 4.0;
        if (a.x > a.y) {
            float high = 0.5 - 0.5 * s.y / (0.42 * near);
            float door = max(abs(d - 2.0) - 0.7, 0.62 - (1.0 - high) - 0.62 + (high - 0.72));
            c = max(c, clamp((0.03 - abs(door)) / max(each, 0.02) + 0.5, 0.0, 1.0) * step(high, 0.75));
        }
    }
    c *= clamp(1.3 - far * 0.06, 0.0, 1.0);
    // from far off they're a dot
    float size = 0.42 / (0.7 + 13.0 * left);
    vec2 h = vec2(s.x, size - s.y) / size * 16.0;
    // they run, and that from behind is one leg at a time
    float step_ = sin(t * 8.0);
    h.y -= 1.2 * abs(step_);
    float each_ = soft / size * 16.0;
    c = part_of(c, h, vec2(-4.0, max(3.5 * step_, 0.0)), vec2(0.0, 12.0), each_);
    c = part_of(c, h, vec2(0.0, max(-3.5 * step_, 0.0)), vec2(4.0, 12.0), each_);
    c = part_of(c, h, vec2(-8.0, 12.0 + max(-4.0 * step_, 0.0)), vec2(-4.0, 24.0), each_);
    c = part_of(c, h, vec2(4.0, 12.0 + max(4.0 * step_, 0.0)), vec2(8.0, 24.0), each_);
    c = part_of(c, h, vec2(-4.0, 12.0), vec2(4.0, 24.0), each_);
    c = part_of(c, h, vec2(-4.0, 24.0), vec2(4.0, 32.0), each_);
    return vec4(vec3(c), 1.0);
}

// How it was outside.
const float SEA = 5.0;

// How high the ground is in a block, and how high the leaves there begin and end, if a tree has any there.
vec3 ground(sampler2D atlas, ivec2 corner, vec2 cell) {
    float h = floor(max((stain(atlas, corner, cell / 230.0).r - 0.30) * 26.0, 0.0) + 5.0 * stain(atlas, corner, cell / 71.0).g);
    vec2 wood = floor(cell / 7.0);
    vec2 tree = wood * 7.0 + 2.0 + floor(vec2(hash(wood), hash(wood + 50.0)) * 4.0);
    vec2 d = abs(cell - tree);
    float far = max(d.x, d.y);
    vec3 all = vec3(h, 0.0, 0.0);
    if (far < 2.5 && hash(wood + 90.0) < 0.6) {
        float root = floor(max((stain(atlas, corner, tree / 230.0).r - 0.30) * 26.0, 0.0) + 5.0 * stain(atlas, corner, tree / 71.0).g);
        if (root > SEA && root < 13.0) {
            if (far < 0.5) {
                all.yz = vec2(root, root + 6.0);
            } else if (d.x + d.y < 3.5) {
                all.yz = root + vec2(3.0, far > 1.5 ? 5.0 : 6.0);
            }
        }
    }
    return all;
}

vec4 the_land(sampler2D atlas, ivec2 corner, Glass g, float t) {
    const vec2 DOTS = vec2(176.0, 120.0);
    vec2 dot_ = floor(g.q * DOTS);
    vec2 s = ((dot_ + 0.5) / DOTS - 0.5) * vec2(1.48, -1.0);
    float turn = 0.5 * sin(t * 0.105);
    vec2 at = vec2(t * 3.2, floor(g.one * 90.0) * 40.0 + 10.0 * sin(t * 0.105));
    vec3 ahead = normalize(vec3(cos(turn), -0.24, sin(turn)));
    vec3 right = normalize(vec3(-ahead.z, 0.0, ahead.x));
    vec3 r = normalize(ahead + 1.15 * (s.x * right + s.y * cross(right, ahead)));
    float under = 0.0;
    for (int i = 0; i < 5; i++) {
        under += max(ground(atlas, corner, at + ahead.xz * float(i * 5 - 4)).x, SEA) / 5.0;
    }
    vec3 from = vec3(at.x, under + 8.5, at.y);

    // a day takes a minute
    float sun = sin(t * 0.10472 + 0.6);
    float day = smoothstep(-0.25, 0.30, sun);
    float dusk = smoothstep(0.45, 0.0, abs(sun - 0.02));
    vec3 sky = mix(mix(vec3(0.50, 0.72, 1.10), vec3(0.14, 0.32, 0.95), smoothstep(0.0, 0.5, r.y)), vec3(1.10, 0.42, 0.12), dusk * smoothstep(0.35, -0.05, r.y));
    sky = mix(vec3(0.010, 0.014, 0.040), sky, day);
    vec3 color = sky;
    if (r.y > 0.0) {
        vec2 to_sun = vec2(dot(r, normalize(vec3(-sin(turn * 0.4), 0.0, 1.0))), r.y - sun * 0.55 - 0.02);
        if (max(abs(to_sun.x + 0.12), abs(to_sun.y)) < 0.055 && r.x > 0.0) {
            color = vec3(1.25, 1.15, 0.70);
        }
        vec2 cloud = floor((from.xz + r.xz / max(r.y, 0.02) * 30.0) / 12.0 + vec2(t * 0.02, 0.0));
        if (r.y > 0.05 && stain(atlas, corner, cloud.yx / vec2(90.0, 160.0)).g > 0.56) {
            color = mix(color, vec3(1.1) * (0.05 + 0.95 * day), 0.7 * smoothstep(0.05, 0.15, r.y));
        }
        color += step(0.994, hash(dot_ + 3.0)) * (1.0 - day) * 0.8;
    }

    r = mix(r, vec3(1e-4), lessThan(abs(r), vec3(1e-4)));
    vec2 cell = floor(from.xz);
    vec2 go = sign(r.xz);
    vec2 each = abs(1.0 / r.xz);
    vec2 next = (cell + max(go, 0.0) - from.xz) / r.xz;
    float near = 0.0;
    vec3 n = vec3(0.0, 1.0, 0.0);
    for (int i = 0; i < 72; i++) {
        float end = min(next.x, next.y);
        float y = from.y + r.y * near;
        float after = from.y + r.y * end;
        vec3 here = ground(atlas, corner, cell);
        float top = max(here.x, SEA);
        float hit = -1.0;
        bool leaf = false;
        if (here.z > 0.0 && min(y, after) < here.z && max(y, after) > here.y) {
            leaf = true;
            hit = y >= here.z ? (here.z - from.y) / r.y : y <= here.y ? (here.y - from.y) / r.y : near;
            n = y >= here.z || y <= here.y ? vec3(0.0, 1.0, 0.0) : n;
        } else if (min(y, after) < top) {
            hit = y < top ? near : (top - from.y) / r.y;
            n = y < top ? n : vec3(0.0, 1.0, 0.0);
        }
        if (hit >= 0.0) {
            vec3 p = from + r * hit;
            vec3 paint;
            bool flat_ = n.y > 0.5;
            if (leaf) {
                paint = here.y == here.x && p.y < here.z - 3.0 ? vec3(0.16, 0.10, 0.045) : vec3(0.05, 0.22, 0.03);
            } else if (here.x < SEA) {
                paint = vec3(0.05, 0.14, 0.50) + 0.10 * step(0.86, fract(p.x * 0.5 + sin(floor(p.z * 2.0)) * 3.0 + t * 0.25)) * day;
            } else {
                float down = here.x - p.y;
                paint = here.x < SEA + 1.0 ? vec3(0.62, 0.55, 0.32) : here.x > 14.0 && down < 1.0 ? vec3(0.85, 0.90, 0.95) : flat_ || down < 0.25 ? vec3(0.17, 0.42, 0.07) : down < 3.0 ? vec3(0.27, 0.16, 0.08) : vec3(0.25);
            }
            // four dots to a side
            vec3 grain = floor(p * 4.0 + n * 0.02);
            paint *= 0.80 + 0.40 * hash(grain.xz + grain.y * 7.0);
            paint *= flat_ ? 1.0 : abs(n.x) > 0.5 ? 0.62 : 0.80;
            vec3 light = mix(vec3(0.07, 0.09, 0.18), mix(vec3(1.35, 1.30, 1.15), vec3(1.2, 0.62, 0.34), dusk), day);
            color = mix(paint * light, sky, smoothstep(26.0, 60.0, hit));
            break;
        }
        if (end > 62.0 || r.y > 0.0 && after > 26.0) {
            break;
        }
        near = end;
        if (next.x < next.y) {
            cell.x += go.x;
            next.x += each.x;
            n = vec3(-go.x, 0.0, 0.0);
        } else {
            cell.y += go.y;
            next.y += each.y;
            n = vec3(0.0, 0.0, -go.y);
        }
    }
    // it only has so many colours, and mixes the others from dots
    vec3 shown = to_srgb(min(color, 1.2)) * 7.0;
    ivec2 b = ivec2(dot_) & 3;
    float order = float(((b.x ^ b.y) & 1) * 8 + (b.y & 1) * 4 + ((b.x ^ b.y) >> 1) * 2 + (b.y >> 1)) / 16.0 + 0.03;
    return vec4(to_linear(floor(shown + order) / 7.0) * 1.05, 1.0);
}

vec4 the_stars(Glass g, float t) {
    vec2 s = (g.q - 0.5) * vec2(1.48, 1.0);
    float c = 0.0;
    for (int i = 0; i < 5; i++) {
        float z = 1.0 - fract(t * 0.11 + float(i) * 0.2);
        vec2 at = s * z * 26.0 + float(i) * 17.0;
        vec2 cell = floor(at);
        vec2 where = vec2(hash(cell), hash(cell + 40.0)) * 0.6 + 0.2;
        float size = 0.05;
        c += disc((at - cell - where), size, max(g.wide * z * 40.0, 0.02)) * (1.0 - z) * min(size / max(g.wide * z * 26.0, size), 1.0);
    }
    return vec4(vec3(min(c * 1.6, 1.2)), 1.0);
}

// Snow, as on a television with no station. Each grain is about a pixel of the tube.
float snow(vec2 q, float time) {
    vec2 grain = floor(q * vec2(200.0, 150.0));
    float frame = floor(time * 30.0);
    float n = hash(grain + frame * vec2(17.0, 31.0));
    // some rows are brighter, and a bar goes down them
    n *= 0.75 + 0.5 * hash(vec2(grain.y, frame));
    n *= 1.0 - 0.45 * smoothstep(0.10, 0.0, abs(fract(q.y - time * 0.23) - 0.5));
    return n;
}

// What's in big letters when the lamps are out.
const int WORDS[24] = int[24](32, 83, 84, 65, 89, 32, 76, 73, 83, 84, 69, 78, 66, 69, 72, 73, 78, 68, 32, 89, 79, 85, 63, 32);

// ---- all of it

// A screen that's on, as light.
vec3 screen(sampler2D atlas, ivec2 corner, Glass g, Now now) {
    float t = now.time + g.one * 900.0;
    vec2 q = g.q;
    vec2 c = q - 0.5;
    float round_ = 1.0 - 1.1 * dot(c, c);
    // the picture is drawn again and again, just too slowly for a camera
    float roll = 0.88 + 0.12 * smoothstep(0.0, 0.35, fract(q.y - now.time * 0.41));
    float lines = mix(0.82 + 0.18 * sin(q.y * 240.0 * 3.14159), 0.82, smoothstep(0.001, 0.004, g.wide));
    round_ *= roll * lines;

    bool ward = now.area.w > 0.5;
    int which = ward ? WARD[int(fract(g.one * 37.0) * 64.0)] : OFFICE[int(fract(g.one * 37.0) * 64.0)];
    ivec4 program = PROGRAMS[which];
    int look = program.w & 15;
    int behind = program.w >> 4;
    if (now.dark > 0.5 && behind != SHOWS_CAMERA && behind != SHOWS_MAP) {
        // the lamps go out and they lose what they had
        float n = snow(q, now.time);
        vec3 light = vec3(0.80, 0.88, 1.0) * mix(n * n * 1.5, 0.45, smoothstep(0.006, 0.03, g.wide));
        float kind = fract(g.one * 83.0);
        if (kind < 0.6) {
            // one word at a time, where there's one
            vec2 at = (q - vec2(0.08, 0.32)) / vec2(0.84, 0.36) * vec2(6.0, 1.0);
            float much = 0.0;
            if (all(greaterThan(at, vec2(0.0))) && at.x < 6.0 && at.y < 1.0 && fract(now.time * 0.31 + kind) < 0.7) {
                int word = int(floor(now.time * 0.31 + kind)) & 3;
                much = dots(atlas, corner, WORDS[word * 6 + int(at.x)], fract(at) * vec2(6.0, 10.0), g.wide * 43.0);
            }
            light = mix(light * 0.10, vec3(1.0, 1.05, 1.1), much);
        }
        return light * round_;
    }

    t = mod(t, float(program.z) / 10.0);
    float done = t / (float(program.z) / 10.0);
    int now_ = int(t * 10.0);
    ivec3 at = written(atlas, corner, ivec2(now_ % 512, program.y + now_ / 512));
    vec2 place = (q - 0.03) / 0.94 * vec2(40.0, 17.0);
    int paint = 0;
    if (behind == SHOWS_LOGO) {
        // it goes from side to side, and gets another colour each time it can't go on
        float a = t * 0.21;
        float b = t * 0.32 + 0.3;
        place -= vec2(26.0 * there_and_back(a), 13.0 * there_and_back(b));
        paint = 9 + (int(floor(a) + floor(b)) * 5) % 6;
    }
    ivec2 cell = ivec2(floor(place));
    ivec3 letter = ivec3(32, 7, 0);
    if (cell.x >= 0 && cell.y >= 0 && cell.x < 40 && cell.y < 17) {
        int row = at.g & 31;
        if ((at.g & 64) != 0 || cell.y < row || cell.y == row && cell.x < at.b) {
            int n = program.x + at.r + cell.y;
            letter = written(atlas, corner, ivec2(n / ROWS_DOWN * 40 + cell.x, ROWS_FROM + n % ROWS_DOWN));
            if (letter.b > 0) {
                letter.r = alive_letter(letter, cell, g, t, done, now.time);
            }
        } else if ((at.g & 32) == 0 && cell.y == row && cell.x == at.b && fract(t * 1.7) < 0.55) {
            letter = ivec3(19, 7, 0);
        }
    }
    vec4 picture = vec4(0.0);
    if (behind == SHOWS_MAP) picture = the_map(atlas, corner, g, t, now);
    else if (behind == SHOWS_CAMERA) picture = the_camera(atlas, corner, g, t, now);
    else if (behind == SHOWS_DEFRAG) picture = the_blocks(g, done, t);
    else if (behind == SHOWS_PONG) picture = the_game(g, t);
    else if (behind == SHOWS_HEART) picture = the_heart(g, t);
    else if (behind == SHOWS_HALL) picture = the_hall(g, t);
    else if (behind == SHOWS_LAND) picture = the_land(atlas, corner, g, t);
    else if (behind == SHOWS_STARS) picture = the_stars(g, t);

    float much = letter.r == 32 ? 0.0 : dots(atlas, corner, letter.r, (place - vec2(cell)) * vec2(6.0, 10.0), g.wide / 0.94 * 240.0);
    int over = letter.g & 15;
    int under = letter.g >> 4;
    vec3 light;
    if (look == LOOK_COLOR) {
        light = mix(mix(pigment(under), picture.rgb, picture.a), pigment(paint > 0 ? paint : over), much);
    } else if (look == LOOK_PAPER) {
        light = mix(vec3(0.78, 0.80, 0.80), vec3(0.03), much);
    } else {
        // what glows does so around the letters too
        vec3 ink = look == LOOK_GREEN ? vec3(0.10, 1.10, 0.35) : look == LOOK_AMBER ? vec3(1.25, 0.62, 0.08) : vec3(0.80, 0.90, 1.02);
        light = ink * (0.020 + mix(picture.r * picture.a, over == 15 ? 1.4 : 1.0, much)) + 0.004;
    }
    return light * round_;
}

// What a television shows: nothing, snow, or the card stations had up at night. `wide` is how much of its width a pixel has.
vec3 television(vec2 q, float wide, float one, Now now) {
    float kind = fract(one * 53.0);
    bool out_ = now.dark > 0.5;
    if (kind < 0.40 && !out_) {
        return vec3(0.0);
    }
    float white = snow(q, now.time);
    vec3 shows = vec3(0.62, 0.72, 0.86) * white;
    if (kind > 0.78 && !out_) {
        // bars of colour with a grey one under them, that roll now and then
        float slot = floor(now.time * 0.31);
        float roll = hash(vec2(slot, one)) > 0.8 ? fract(now.time * 0.9) : 0.0;
        vec2 at = vec2(q.x + 0.004 * sin(q.y * 90.0 + now.time * 30.0) * step(0.001, roll), fract(q.y + roll));
        int bar = 7 - int(clamp(at.x, 0.0, 0.999) * 7.0);
        vec3 color = vec3(float(bar & 2) / 2.0, float(bar & 4) / 4.0, float(bar & 1));
        color = at.y > 0.74 ? vec3(floor(at.x * 6.0) / 5.0) : color * 0.75;
        shows = mix(to_linear(color * 0.9), shows, 0.10);
    } else {
        // something in it that's nearly a picture
        float band = smoothstep(0.10, 0.0, abs(fract(q.y - now.time * 0.13) - 0.5));
        shows *= 0.55 + 0.45 * band + 0.25 * sin(q.y * 7.0 + now.time * 0.7);
    }
    // its lines, and its corners
    shows *= mix(0.72 + 0.28 * sin(q.y * 628.0), 0.80, smoothstep(0.002, 0.006, wide));
    vec2 rim = smoothstep(0.0, 0.06, min(q, 1.0 - q));
    return shows * rim.x * rim.y * (0.94 + 0.06 * sin(now.time * 50.0));
}
