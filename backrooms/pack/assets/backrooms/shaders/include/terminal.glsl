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

// Somebody who stands at `at`, as far along a ray as they are. They're flat, and always face it.
float somebody(vec3 from, vec3 r, vec2 at, float sway) {
    vec2 d = at - from.xz;
    float l = dot(r.xz, r.xz);
    float s = dot(d, r.xz) / l;
    float y = from.y + r.y * s;
    if (s <= 0.0 || y < 0.0 || y > 1.82) {
        return 1e6;
    }
    float side = (d.x * r.z - d.y * r.x) / sqrt(l);
    float a = abs(side + sway * 0.02 * y);
    float half_ = 0.0;
    if (y > 1.50) {
        half_ = sqrt(max(0.0132 - pow((y - 1.665) * 0.78, 2.0), 0.0));
    } else if (y > 1.44) {
        half_ = 0.055;
    } else if (y > 0.86) {
        half_ = mix(0.20, 0.245, smoothstep(0.9, 1.3, y)) * sqrt(clamp((1.47 - y) / 0.10, 0.0, 1.0));
    } else if (a > 0.015) {
        half_ = mix(0.13, 0.185, y / 0.86);
    }
    return a < half_ ? s : 1e6;
}

// What a camera under the ceiling sees. The first is over the screen, and sees who's in front of it.
vec4 the_camera(sampler2D atlas, ivec2 corner, Glass g, float t, Now now) {
    vec2 q = (floor(g.q * vec2(230.0, 156.0)) + 0.5) / vec2(230.0, 156.0);
    float into = mod(t, 34.0);
    int which = into < 10.0 ? 0 : into < 17.0 ? 1 : into < 27.0 ? 0 : 2;
    float since = which == 1 ? into - 10.0 : which == 2 ? into - 27.0 : into < 10.0 ? into : into - 17.0;
    vec3 from;
    vec3 to;
    if (which == 0) {
        vec2 out_ = abs(g.n.x) > abs(g.n.z) ? vec2(sign(g.n.x), 0.0) : vec2(0.0, sign(g.n.z));
        vec2 at = g.p.xz;
        for (int i = 0; i < 4; i++) {
            ivec2 next = ivec2(floor(at + out_));
            if (is_wall(atlas, corner, next + to_sheet(g.base + next) + g.base)) {
                break;
            }
            at += out_;
        }
        // to one side of the room, if there's one
        vec2 aside = vec2(-out_.y, out_.x);
        ivec2 beside = ivec2(floor(at + aside));
        if (!is_wall(atlas, corner, beside + to_sheet(g.base + beside) + g.base)) {
            at += aside * 0.9;
        }
        from = vec3(at.x, TOP - 0.22, at.y);
        to = vec3(g.p.x, 0.75, g.p.z);
    } else {
        // any place that isn't a wall
        ivec2 cell = ivec2(floor(g.p.xz));
        for (int i = 0; i < 8; i++) {
            vec2 r = vec2(hash(vec2(float(i * 3 + which * 40), g.one * 71.0)), hash(vec2(float(i * 5 + which * 40) + 9.0, g.one * 37.0)));
            cell = ivec2(floor(g.p.xz)) + ivec2(floor((r - 0.5) * 44.0));
            if (!is_wall(atlas, corner, cell + to_sheet(g.base + cell) + g.base)) {
                break;
            }
        }
        float a = 6.2831853 * hash(vec2(g.one * 53.0, float(which))) + 0.7 * sin(t * 0.33);
        from = vec3(vec2(cell) + 0.5, TOP - 0.22).xzy;
        to = from + vec3(cos(a), -0.42, sin(a));
    }
    vec3 ahead = normalize(to - from);
    vec3 right = normalize(vec3(-ahead.z, 0.0, ahead.x));
    vec3 up = cross(right, ahead);
    vec2 s = (q - 0.5) * vec2(1.48, -1.0);
    s *= 1.0 + 0.45 * dot(s, s);
    vec3 r = normalize(ahead + 1.5 * (s.x * right + s.y * up));
    vec4 there = traced(atlas, corner, from, g.base, from - g.you, r, 0.05, now);
    float c = dot(there.rgb, vec3(0.30, 0.59, 0.11)) * 1.9;
    float near = somebody(from, r, g.you.xz, sin(t * 0.8));
    if (near < there.w) {
        c = 0.030 + 0.10 * c;
    }
    // now and then somebody else is there for a moment
    if (which != 0 && hash(vec2(floor(t * 2.0), g.one * 19.0)) < 0.10) {
        vec3 far = from + vec3(ahead.x, 0.0, ahead.z) * 4.2;
        if (somebody(from, r, far.xz, 0.0) < there.w) {
            c = 0.012;
        }
    }
    c = c / (0.35 + c);
    float frame = floor(t * 25.0);
    c += (hash(floor(q * vec2(230.0, 156.0)) + frame * vec2(3.1, 7.7)) - 0.5) * (0.10 + 0.25 * now.dark);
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
    vec2 h = vec2(s.x, 0.42 * size / 0.42 - s.y) / size;
    float body = somebody(vec3(0.0, h.y * 0.9, 0.0), vec3(0.0, 0.0, 1.0), vec2(h.x * 0.9, 1.0), sin(t));
    if (body < 2.0) {
        c = 0.0;
    } else if (somebody(vec3(0.0, h.y * 0.9, 0.0), vec3(0.0, 0.0, 1.0), vec2(abs(h.x) * 0.9 - 0.03, 1.0), sin(t)) < 2.0) {
        c = 1.2;
    }
    return vec4(vec3(c), 1.0);
}

// It looks at you.
vec4 the_eye(Glass g, float t) {
    vec2 s = (g.q - 0.5) * vec2(1.48, 1.0) * 2.0;
    vec3 way = normalize(g.you - g.p);
    vec3 right = normalize(vec3(g.n.z, 0.0, -g.n.x));
    vec2 look = vec2(dot(way, right), -way.y - 0.1);
    // it's quick, and can't quite keep still
    look += 0.03 * (vec2(hash(vec2(floor(t * 1.7), 1.0)), hash(vec2(floor(t * 1.7), 2.0))) - 0.5);
    float soft = g.wide * 3.4;
    float shut = 1.0 - smoothstep(0.0, 0.10, abs(fract(t * 0.13 + 0.05 * sin(t * 0.05)) - 0.5) - 0.012);
    float open = 0.62 * (1.0 - 0.97 * shut);
    float lid = open * (1.0 - pow(abs(s.x) / 1.18, 2.0));
    float in_ = clamp((lid - abs(s.y + 0.02)) / soft + 0.5, 0.0, 1.0) * step(abs(s.x), 1.18);
    vec2 d = s - look * vec2(0.62, 0.34);
    float r = length(d);
    float a = atan(d.y, d.x);
    float streaks = 0.55 + 0.45 * sin(a * 24.0 + 3.0 * sin(a * 7.0)) * sin(a * 11.0 + r * 9.0);
    float iris = mix(0.34 + 0.35 * streaks, 0.10, smoothstep(0.30, 0.43, r));
    float white = 0.85 - 0.35 * dot(s, s) * 0.6;
    // veins
    white *= 1.0 - 0.35 * smoothstep(0.035, 0.0, abs(sin(s.y * 9.0 + 2.0 * sin(s.x * 5.0)) * 0.12)) * smoothstep(0.55, 1.1, abs(s.x));
    float pupil = 0.17 + 0.03 * sin(t * 0.6) + 0.06 * smoothstep(4.0, 1.0, length(g.you - g.p));
    float c = mix(white, iris, clamp((0.43 - r) / soft + 0.5, 0.0, 1.0));
    c = mix(c, 0.0, clamp((pupil - r) / soft + 0.5, 0.0, 1.0));
    c += 0.8 * disc(d - vec2(-0.12, -0.14), 0.05, soft);
    c *= 0.65 + 0.35 * smoothstep(0.0, 0.25, lid - abs(s.y));
    float rim = line(abs(s.y + 0.02) - max(lid, 0.0), 0.012, soft) * step(abs(s.x), 1.18);
    return vec4(vec3(max(c * in_, 0.7 * rim)), 1.0);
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
    else if (behind == SHOWS_EYE) picture = the_eye(g, t);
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
